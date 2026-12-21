#!/usr/bin/env bash
# reliability.sh - timed cleanup -> deploy -> verify cycles with idempotency and leftover checks (G4).
#
# Usage: reliability.sh <repo-dir> --context NAME [--cycles 3] [--end deployed|clean] [-n NS]
#
# Per cycle: cleanup (then a leftovers check), deploy (per step when deploy.sh has --list-steps, else
# one `deploy`), verify (every row must be PASS or WARN, no FAIL). After the last cycle:
#   idempotency: snapshot (Secrets labelled app.kubernetes.io/part-of=<name>: uid + resourceVersion;
#                pods: uid + restart count; helm releases: revision), run `deploy` again, snapshot again;
#                a regenerated Secret, a restarted or recreated pod, or a helm revision that moved by more than
#                one fails (an upgrade always adds one revision).
#   --end clean  also cleans up once more and checks leftovers; --end deployed (default) leaves it deployed.
# Leftovers: labelled resources cluster-wide plus tests/live/leftovers.txt in the repo (optional; `KIND[/NAME] NAMESPACE|-` per
#   line ("-" = cluster-scoped; NAME pins one object in a shared namespace; `#` comments).
# Outputs in the run dir: timings.tsv (cycle, phase, seconds, rc), idempotency.txt, leftovers.txt,
#   compat-row.md (a draft COMPATIBILITY.md row to review and paste). Exit non-zero names the failing phase.
set -uo pipefail
# shellcheck source=_lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

usage() { sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

REPO=""; CTX=""; CYCLES=3; END=deployed; NS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --context) [ $# -ge 2 ] || usage; CTX="$2"; shift ;;
    --cycles) [ $# -ge 2 ] || usage; CYCLES="$2"; shift ;;
    --end) [ $# -ge 2 ] || usage; END="$2"; shift ;;
    -n) [ $# -ge 2 ] || usage; NS="$2"; shift ;;
    -h|--help) usage ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) [ -z "$REPO" ] || usage; REPO="$1" ;;
  esac
  shift
done
[ -n "$REPO" ] && [ -d "$REPO" ] || usage
case "$END" in deployed|clean) ;; *) usage ;; esac
grep -Eq '^[1-9][0-9]*$' <<<"$CYCLES" || usage
REPO="$(cd "$REPO" && pwd)"
[ -f "$REPO/deploy.sh" ] && [ -f "$REPO/demo.yaml" ] || db_die "$REPO is not a demo repo (deploy.sh/demo.yaml missing)"
db_need yq jq
db_require_context "$CTX"
NAME="$(db_demo_name "$REPO")"
[ -n "$NS" ] || NS="$(yq '.namespaces[0]' "$REPO/demo.yaml")"
db_start "$NAME" reliability
TIMINGS="$DB_RUN_DIR/timings.tsv"; : > "$TIMINGS"
LEFT="$DB_RUN_DIR/leftovers.txt"; : > "$LEFT"
LABEL="app.kubernetes.io/part-of=$NAME"

demo() { ( cd "$REPO" && bash deploy.sh "$@" ); }
VOUT="$DB_RUN_DIR/verify.tsv"
demo_verify() { : > "$VOUT"; ( cd "$REPO" && TOOLKIT_OPS_RESULTS="$VOUT" bash deploy.sh verify -n "$NS" ); }

die_phase() { db_say "FAILED phase: $1 ($2). Logs: $DB_RUN_DIR"; exit 1; }

timed() { # CYCLE PHASE CMD...
  local c="$1" ph="$2" t0 dt rc
  shift 2
  t0="$(date +%s)"
  db_quiet "$DB_RUN_DIR/c$c-$ph.log" "$@"; rc=$?
  dt=$(( $(date +%s) - t0 ))
  printf '%s\t%s\t%s\t%s\n' "$c" "$ph" "$dt" "$rc" >> "$TIMINGS"
  db_say "  cycle $c  $ph  ${dt}s  rc=$rc"
  return "$rc"
}

STEPS_RAW="$(cd "$REPO" && bash deploy.sh --list-steps 2>/dev/null)" || STEPS_RAW=""
STEPS="$(printf '%s\n' "$STEPS_RAW" | tr -s ' \t' '\n\n' | grep -v '^$' || true)"
[ -n "$STEPS" ] || db_warn "deploy.sh has no --list-steps (update from the template); timing the whole deploy only"

check_leftovers() { # LABEL
  local found="" out
  out="$(oc get all,configmap,secret,pvc,serviceaccount,role,rolebinding,route,networkpolicy -A -l "$LABEL" -o name 2>/dev/null || true)"
  [ -z "$out" ] || found="$out"
  if [ -f "$REPO/tests/live/leftovers.txt" ]; then
    # Template contract, one per line: KIND[/NAME] NAMESPACE|-   ("-" = cluster-scoped)
    local ref where
    while read -r ref where _; do
      case "$ref" in ''|'#'*) continue ;; esac
      if [ -z "$where" ]; then db_warn "leftovers.txt: '$ref' has no NAMESPACE column (use - for cluster-scoped); skipped"; continue; fi
      if [ "$where" = "-" ]; then
        out="$(oc get "$ref" --ignore-not-found -o name 2>/dev/null || true)"
      else
        out="$(oc get "$ref" -n "$where" --ignore-not-found -o name 2>/dev/null || true)"
      fi
      [ -z "$out" ] || found="$found
$where: $out"
    done < "$REPO/tests/live/leftovers.txt"
  fi
  if [ -n "$found" ]; then
    { echo "[$1] leftovers:"; printf '%s\n' "$found"; } | db_mask | tee -a "$LEFT" >> "$DB_RUN_LOG"
    return 1
  fi
  echo "[$1] none" >> "$LEFT"
  return 0
}

snapshot() {
  oc get secret -n "$NS" -l "$LABEL" -o json 2>/dev/null | jq -r '.items[]? | "secret \(.metadata.name) uid=\(.metadata.uid) rv=\(.metadata.resourceVersion)"'
  oc get pods -n "$NS" -o json 2>/dev/null | jq -r '.items[]? | "pod \(.metadata.name) uid=\(.metadata.uid) restarts=\([.status.containerStatuses[]?.restartCount] | add // 0)"'
  if command -v helm >/dev/null 2>&1; then
    helm list -n "$NS" -o json 2>/dev/null | jq -r '.[]? | "helm \(.name) revision=\(.revision)"'
  fi
}

db_say "reliability: $NAME  namespace $NS  cycles $CYCLES  end $END  (run dir $DB_RUN_DIR)"
c=1
while [ "$c" -le "$CYCLES" ]; do
  db_say "cycle $c/$CYCLES"
  timed "$c" cleanup demo cleanup -n "$NS" || die_phase "cycle $c cleanup" "deploy.sh cleanup failed"
  check_leftovers "cycle $c after cleanup" || die_phase "cycle $c cleanup" "leftovers remain (see $LEFT)"
  t0="$(date +%s)"
  if [ -n "$STEPS" ]; then
    for s in $STEPS; do
      timed "$c" "deploy:$s" demo deploy --only "$s" -n "$NS" || die_phase "cycle $c deploy step $s" "step failed"
    done
  else
    timed "$c" deploy demo deploy -n "$NS" || die_phase "cycle $c deploy" "deploy failed"
  fi
  printf '%s\t%s\t%s\t%s\n' "$c" deploy-total "$(( $(date +%s) - t0 ))" 0 >> "$TIMINGS"
  timed "$c" verify demo_verify || die_phase "cycle $c verify" "verify failed or reported FAIL rows"
  if [ -n "$(awk -F'\t' '$3=="FAIL"' "$VOUT")" ]; then die_phase "cycle $c verify" "FAIL rows in verify output"; fi
  c=$((c + 1))
done

# idempotency on the final deployed state
db_say "idempotency: redeploy over a deployed demo"
IDEM="$DB_RUN_DIR/idempotency.txt"
snapshot > "$DB_RUN_DIR/snap-before.txt"
timed "$CYCLES" redeploy demo deploy -n "$NS" || die_phase "idempotency redeploy" "second deploy failed"
snapshot > "$DB_RUN_DIR/snap-after.txt"
helm_rev_jumps() {
  awk '$1 == "helm" { split($3, kv, "="); if (FILENAME == ARGV[1]) b[$2] = kv[2]; else a[$2] = kv[2] }
       END { for (r in a) if (!(r in b) || a[r] - b[r] > 1) print "helm " r " revision " (r in b ? b[r] : "none") " -> " a[r] }' "$1" "$2"
}
grep -v '^helm ' "$DB_RUN_DIR/snap-before.txt" > "$DB_RUN_DIR/snap-before.nohelm"
grep -v '^helm ' "$DB_RUN_DIR/snap-after.txt" > "$DB_RUN_DIR/snap-after.nohelm"
{ diff "$DB_RUN_DIR/snap-before.nohelm" "$DB_RUN_DIR/snap-after.nohelm"; helm_rev_jumps "$DB_RUN_DIR/snap-before.txt" "$DB_RUN_DIR/snap-after.txt"; } > "$IDEM.diff" 2>&1
if [ ! -s "$IDEM.diff" ]; then
  echo "idempotent: no Secret or pod changed; helm revisions moved by at most one" | tee "$IDEM" >> "$DB_RUN_LOG"
else
  { echo "NOT idempotent: a second deploy changed live objects"; db_mask < "$IDEM.diff"
    grep -q 'restarts=' "$IDEM.diff" && echo "(includes a pod restart or recreation)"; } | tee "$IDEM" | tee -a "$DB_RUN_LOG"
  die_phase "idempotency" "second deploy changed objects; see $IDEM"
fi

if [ "$END" = clean ]; then
  timed "$CYCLES" final-cleanup demo cleanup -n "$NS" || die_phase "final cleanup" "cleanup failed"
  check_leftovers "final cleanup" || die_phase "final cleanup" "leftovers remain (see $LEFT)"
fi

# summary + COMPATIBILITY row draft
db_say "timings (seconds):"
awk -F'\t' '$2=="cleanup"||$2=="deploy-total"||$2=="verify"{t[$1]=t[$1] sprintf(" %s=%s", $2, $3)} END{for (k in t) printf "  cycle %s:%s\n", k, t[k]}' "$TIMINGS" | sort | tee -a "$DB_RUN_LOG"
VER="$(yq '.version' "$REPO/demo.yaml")"
RHOAI="$(oc get datasciencecluster -o jsonpath='{.items[0].status.release.version}' 2>/dev/null | cut -d. -f1,2)"
[ -n "$RHOAI" ] || RHOAI="$(yq '.rhoai.max_tested' "$REPO/demo.yaml")"
OCP="$(oc get clusterversion version -o jsonpath='{.status.desired.version}' 2>/dev/null | cut -d. -f1,2)"
[ -n "$OCP" ] || OCP="?"
DEPLOY_MAX="$(awk -F'\t' '$2=="deploy-total"&&$3>m{m=$3} END{print m+0}' "$TIMINGS")"
printf '| %s | %s | tested | %s, <cluster type> | v%s: %s cycles ok, idempotent, zero leftovers, slowest deploy %ss |\n' \
  "$RHOAI" "$OCP" "$(date +%Y-%m-%d)" "$VER" "$CYCLES" "$DEPLOY_MAX" | tee "$DB_RUN_DIR/compat-row.md" >> "$DB_RUN_LOG"
db_say "COMPATIBILITY row draft: $DB_RUN_DIR/compat-row.md (review the cluster type, then paste into COMPATIBILITY.md)"
db_say "RELIABILITY PASS"
exit 0
