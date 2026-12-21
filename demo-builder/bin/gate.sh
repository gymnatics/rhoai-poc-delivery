#!/usr/bin/env bash
# gate.sh - offline quality gate (G3) for a demo repo. Read-only: changes nothing in the repo.
#
# Usage: gate.sh <repo-dir>
# Checks: bash -n, shellcheck -S warning, kustomize build of every kustomization, offline render,
#         rdk validate, rdk redact --tracked, scan-public, tsc, playwright --list, offline tests,
#         and a warning for literal credential assignments.
# Output: a PASS/WARN/SKIP/FAIL table. Exit 0 only when nothing FAILs.
# Node tools run through `npx --no-install` (run `npm ci` in the repo first).
set -uo pipefail
# shellcheck source=_lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

[ $# -eq 1 ] && [ -d "$1" ] || { sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }
REPO="$(cd "$1" && pwd)"
[ -f "$REPO/demo.yaml" ] || db_die "$REPO/demo.yaml not found (not a demo repo)"
NAME="$(db_demo_name "$REPO")"
db_start "${NAME:-unknown}" gate
SCAN="$(dirname "${BASH_SOURCE[0]}")/../scripts/scan-public.sh"
cd "$REPO" || exit 2

RESULTS="$DB_RUN_DIR/gate.tsv"; : > "$RESULTS"
FAILS=0
# rec ID STATUS DETAIL
rec() {
  printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$RESULTS"
  [ "$2" != FAIL ] || FAILS=$((FAILS + 1))
}
# check ID CMD...: PASS when the command exits 0 (output kept in the run dir, masked).
check() {
  local id="$1"; shift
  if db_quiet "$DB_RUN_DIR/$id.log" "$@"; then rec "$id" PASS ""
  else rec "$id" FAIL "see $DB_RUN_DIR/$id.log"; fi
}
skip_or_check() { # ID TOOL CMD... : SKIP when TOOL is missing
  local id="$1" tool="$2"; shift 2
  if command -v "$tool" >/dev/null 2>&1; then check "$id" "$@"; else rec "$id" SKIP "$tool not installed"; fi
}

SHFILES="$(find . -name '*.sh' -not -path './node_modules/*' -not -path './.git/*' | sort)"

bad=0
for f in $SHFILES; do bash -n "$f" >>"$DB_RUN_DIR/bash-n.log" 2>&1 || bad=1; done
if [ "$bad" -eq 0 ]; then rec bash-n PASS ""; else rec bash-n FAIL "see $DB_RUN_DIR/bash-n.log"; fi

# shellcheck disable=SC2086
if [ -n "$SHFILES" ]; then skip_or_check shellcheck shellcheck shellcheck -S warning $SHFILES; else rec shellcheck SKIP "no shell files"; fi

# kustomize: every kustomization except Components (cannot build standalone)
if command -v kustomize >/dev/null 2>&1; then
  bad=0; n=0
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    d="$(dirname "$k")"
    grep -q '^kind: Component' "$k" && continue
    n=$((n + 1))
    db_quiet "$DB_RUN_DIR/kustomize.log" kustomize build "$d" >/dev/null || { bad=1; echo "kustomize failed: $d" >> "$DB_RUN_DIR/kustomize.log"; }
  done <<EOF_K
$(find . \( -name kustomization.yaml -o -name kustomization.yml \) -not -path './node_modules/*' -not -path './.git/*' | sort)
EOF_K
  if [ "$bad" -eq 0 ]; then rec kustomize PASS "$n built"; else rec kustomize FAIL "see $DB_RUN_DIR/kustomize.log"; fi
else
  rec kustomize SKIP "kustomize not installed"
fi

check render env DEMO_OFFLINE=true DEMO_APPS_DOMAIN=apps.example.com bash deploy.sh render
check rdk-validate npx --no-install rdk validate .
check rdk-redact npx --no-install rdk redact --tracked
if [ -f "$SCAN" ]; then check scan-public bash "$SCAN" "$REPO"; else rec scan-public FAIL "scan-public.sh not found next to the skill"; fi
check tsc npx --no-install tsc --noEmit
check playwright-list npx --no-install playwright test --list
if [ -f tests/offline/run.sh ]; then check offline-tests bash tests/offline/run.sh; else rec offline-tests FAIL "tests/offline/run.sh missing"; fi

# literal credential assignments (warning only; the pre-commit hook and scan-public are the hard checks)
hits="$(git grep -nIiE '(pwd|passwd|password|secret|token)[a-z_]*=[A-Za-z0-9+/_.-]{6,}' -- . ':!package-lock.json' ':!*.lock' 2>/dev/null | grep -v -e 'tests/' -e '\$' | cut -c1-120 || true)"
if [ -n "$hits" ]; then
  printf '%s\n' "$hits" | db_mask > "$DB_RUN_DIR/credential-literals.log"
  rec credential-literals WARN "$(printf '%s\n' "$hits" | wc -l | tr -d ' ') possible literal(s), see $DB_RUN_DIR/credential-literals.log"
else
  rec credential-literals PASS ""
fi

db_say "gate: $NAME ($REPO)"
{ printf 'CHECK\tSTATUS\tDETAIL\n'; cat "$RESULTS"; } | db_mask | { if command -v column >/dev/null 2>&1; then column -t -s "$(printf '\t')"; else cat; fi; } | tee -a "$DB_RUN_LOG"
if [ "$FAILS" -eq 0 ]; then db_say "GATE PASS"; exit 0; fi
db_say "GATE FAIL ($FAILS failing)"; exit 1
