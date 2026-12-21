#!/usr/bin/env bash
# Offline tests for demo-builder/bin/*.sh. No cluster, no network, no GitHub: stub gh, oc and npx are put
# first on PATH, git runs against local bare repositories, and the template is cloned from a local checkout.
#
# Usage: bash demo-builder/tests/run-tests.sh
# Env:   TEMPLATE_DIR  local clone of rhoai-demo-template (default ~/rhoai-demos-src/rhoai-demo-template;
#                      the scaffold tests are skipped, with a note, when it is missing)
# Needs: git, yq v4 (mikefarah), jq, kustomize, shellcheck. Works with bash 3.2.
# `[ ... ] && [ ... ]; expect ... $?` reads the status of the whole chain, which is what these checks want.
# shellcheck disable=SC2319
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HERE/../bin"
TEMPLATE_DIR="${TEMPLATE_DIR:-$HOME/rhoai-demos-src/rhoai-demo-template}"

for t in git yq jq kustomize shellcheck; do
  command -v "$t" >/dev/null 2>&1 || { echo "ERROR: $t is required"; exit 2; }
done

PASS=0; FAIL=0
ok()  { PASS=$((PASS + 1)); echo "ok   - $1"; }
bad() { FAIL=$((FAIL + 1)); echo "FAIL - $1"; }
expect() { if [ "$2" = 0 ]; then ok "$1"; else bad "$1"; [ -z "${3:-}" ] || sed 's/^/       /' <<<"$3" | head -20; fi; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/db-tests.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home"
REAL_PATH="$PATH"

# isolation
export HOME="$TMP/home"
export DEMO_BUILDER_STATE="$TMP/state"
export POC_BLOCKLIST=/dev/null
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
export GIT_AUTHOR_NAME=tester GIT_AUTHOR_EMAIL=tester@example.invalid
export GIT_COMMITTER_NAME=tester GIT_COMMITTER_EMAIL=tester@example.invalid
export KUBECONFIG=/dev/null
FAKE_SECRET="fake-tok-9f8e7d6c5b4a3210"
export FAKE_API_TOKEN="$FAKE_SECRET"
export STUB_GH_LOG="$TMP/gh.log" STUB_OC_LOG="$TMP/oc.log" STUB_NPX_LOG="$TMP/npx.log"
export STUB_CTX="ctx-test" STUB_STATE="$TMP/stubstate"
: > "$STUB_GH_LOG"; : > "$STUB_OC_LOG"; : > "$STUB_NPX_LOG"; mkdir -p "$STUB_STATE"

# ---- stubs ---------------------------------------------------------------------------------------------
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "gh $*" >> "$STUB_GH_LOG"
case "$*" in
  "run list"*) printf '[{"headSha":"%s","conclusion":"%s"}]\n' "${STUB_CI_SHA:-none}" "${STUB_CI_RESULT:-success}" ;;
  "repo create"*|"pr create"*) echo "https://github.com/example/stub/pull/1" ;;
  *"merge"*) echo "stub gh: merge must never be called" >&2; exit 99 ;;
esac
exit 0
STUB
cat > "$TMP/bin/helm" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  "list -n "*"-o json") r="$(cat "$STUB_STATE/helm-rev" 2>/dev/null || echo 1)"; printf '[{"name":"demo","revision":"%s"}]\n' "$r" ;;
esac
exit 0
STUB
chmod +x "$TMP/bin/helm"
cat > "$TMP/bin/npx" <<'STUB'
#!/usr/bin/env bash
echo "npx $*" >> "$STUB_NPX_LOG"
exit 0
STUB
cat > "$TMP/bin/oc" <<'STUB'
#!/usr/bin/env bash
echo "oc $*" >> "$STUB_OC_LOG"
S="$STUB_STATE"
R="$(cat "$S/restarts" 2>/dev/null || echo 0)"
case "$*" in
  "config current-context") echo "${STUB_CTX:-ctx-test}" ;;
  "get pods"*"-o json"*)
    if [ -f "$S/imagepull" ]; then
      echo '{"items":[{"metadata":{"name":"app-1","uid":"uid-pod-1"},"status":{"containerStatuses":[{"name":"main","restartCount":0,"state":{"waiting":{"reason":"ImagePullBackOff"}}}]}}]}'
    elif [ -f "$S/deployed" ]; then
      echo '{"items":[{"metadata":{"name":"app-1","uid":"uid-pod-1"},"status":{"containerStatuses":[{"name":"main","restartCount":'"$R"',"state":{"running":{}}}]}}]}'
    else echo '{"items":[]}'; fi ;;
  "get builds"*"-o json"*) echo '{"items":[]}' ;;
  "get secret"*"-o json"*)
    if [ -f "$S/deployed" ]; then echo '{"items":[{"metadata":{"name":"s1","uid":"uid-s1","resourceVersion":"11"}}]}'; else echo '{"items":[]}'; fi ;;
  "get all,"*"-o name"*) [ -f "$S/leftover" ] && echo "secret/leftover-1"; exit 0 ;;
  "get maassubscription/demo-sub -n models-as-a-service --ignore-not-found -o name") [ -f "$S/leftover-named" ] && echo "maassubscription.maas.opendatahub.io/demo-sub"; exit 0 ;;
  "get datasciencecluster"*) echo "3.6.0" ;;
  "get clusterversion"*) echo "4.22.1" ;;
  *) echo "stub oc output for: $* (token $FAKE_API_TOKEN, console https://console.apps.cluster-abc.example.org)" ;;
esac
exit 0
STUB
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$REAL_PATH"

# stub demo repo: a deploy.sh with --list-steps, --only, verify TSV, controllable failures
mk_stub_demo() { # DIR [nolist]
  local d="$1"
  mkdir -p "$d"
  cat > "$d/demo.yaml" <<'YAML'
schemaVersion: 1
name: stubdemo
version: 0.1.0
rhoai: {min: "3.6", max_tested: "3.6", tested: ["3.6"]}
namespaces: [stub-ns]
YAML
  cat > "$d/deploy.sh" <<'STUB'
#!/usr/bin/env bash
S="$STUB_STATE"
echo "deploy.sh $*" >> "$S/deploy.log"
cmd=""; only=""
while [ $# -gt 0 ]; do
  case "$1" in
    --list-steps) [ -z "${STUB_NO_LIST:-}" ] || { echo "unknown argument: --list-steps" >&2; exit 2; }; printf 'preflight\nmanifests\nwait\n'; exit 0 ;;
    deploy|verify|cleanup) cmd="$1" ;;
    --only) only="$2"; shift ;;
    -n) shift ;;
  esac
  shift
done
case "$cmd" in
  deploy)
    echo "deploying step=${only:-all} token=$FAKE_API_TOKEN host=console.apps.cluster-abc.example.org"
    if [ -z "$only" ]; then
      if [ -f "$S/deployed" ] && [ "${STUB_INJECT_RESTART:-}" = 1 ]; then echo $(( $(cat "$S/restarts" 2>/dev/null || echo 0) + 1 )) > "$S/restarts"; fi
      echo $(( $(cat "$S/helm-rev" 2>/dev/null || echo 0) + ${STUB_HELM_BUMP:-1} )) > "$S/helm-rev"
      touch "$S/deployed"; exit 0
    fi
    [ "$only" != "${STUB_FAIL_STEP:-}" ] || { echo "step $only failed on purpose"; exit 1; }
    [ "$only" != "${STUB_IMAGEPULL_STEP:-}" ] || { touch "$S/imagepull"; sleep 30; }
    [ "$only" != "${STUB_HANG_STEP:-}" ] || sleep 30
    [ "$only" != wait ] || touch "$S/deployed"
    ;;
  verify)
    printf 'stub\tconfigmap\tPASS\tpresent\t\n' >> "${TOOLKIT_OPS_RESULTS:-/dev/stdout}"
    [ -z "${STUB_VERIFY_FAIL:-}" ] || { printf 'stub\tpods\tFAIL\tnot ready\thint\n' >> "${TOOLKIT_OPS_RESULTS:-/dev/stdout}"; exit 1; }
    ;;
  cleanup) rm -f "$S/deployed" "$S/imagepull" ;;
esac
exit 0
STUB
}
reset_stub_state() { rm -rf "$STUB_STATE"; mkdir -p "$STUB_STATE"; : > "$STUB_OC_LOG"; unset STUB_FAIL_STEP STUB_IMAGEPULL_STEP STUB_HANG_STEP STUB_INJECT_RESTART STUB_VERIFY_FAIL STUB_NO_LIST STUB_HELM_BUMP; }

# ---- 1. new-demo ----------------------------------------------------------------------------------------
NAME=scaffold-test
mkdir -p "$DEMO_BUILDER_STATE/$NAME"
printf '# PRD\n\nStatus: draft\n' > "$DEMO_BUILDER_STATE/$NAME/PRD.md"
OUT="$(bash "$BIN/new-demo.sh" "$NAME" --dest "$TMP/src" 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && grep -q 'not approved' <<<"$OUT"; expect "new-demo refuses an unapproved PRD" $? "$OUT"
printf '# PRD\n\nStatus: approved\n' > "$DEMO_BUILDER_STATE/$NAME/PRD.md"
OUT="$(bash "$BIN/new-demo.sh" "$NAME" --dest "$TMP/src" 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && grep -q 'PLAN only' <<<"$OUT"; expect "new-demo without flags prints a plan, rc 0" $? "$OUT"
[ ! -s "$STUB_GH_LOG" ] && [ ! -e "$TMP/src/$NAME" ]; expect "new-demo without flags makes no gh calls and creates nothing" $?
bash "$BIN/new-demo.sh" "Bad_Name" --dest "$TMP/src" >/dev/null 2>&1; [ $? -ne 0 ]; expect "new-demo rejects an invalid name" $?
bash "$BIN/new-demo.sh" "$NAME" --dest "$TMP/src" --with nonsense --local /nonexistent >/dev/null 2>&1; [ $? -ne 0 ]; expect "new-demo rejects an unknown --with module" $?

SCAFFOLD="$TMP/src/$NAME"
if [ -d "$TEMPLATE_DIR/.git" ]; then
  OUT="$(bash "$BIN/new-demo.sh" "$NAME" --dest "$TMP/src" --local "$TEMPLATE_DIR" 2>&1)"; rc=$?
  expect "new-demo --local scaffolds, rc 0" "$rc" "$OUT"
  [ "$(yq '.name' "$SCAFFOLD/demo.yaml")" = "$NAME" ] && [ "$(yq '.version' "$SCAFFOLD/demo.yaml")" = "0.1.0" ]; expect "demo.yaml name and version renamed" $?
  [ "$(jq -r '.name' "$SCAFFOLD/package.json")" = "$NAME" ]; expect "package.json name renamed" $?
  ! git -C "$SCAFFOLD" grep -qI 'example-demo' -- . ':!package-lock.json'; expect "no example-demo left in tracked files" $?
  grep -q "^DEMO_NAME=\"$NAME\"" "$SCAFFOLD/deploy.sh"; expect "deploy.sh DEMO_NAME renamed" $?
  [ -L "$SCAFFOLD/PRD.md" ] && [ -L "$SCAFFOLD/Decisions.md" ]; expect "PRD.md and Decisions.md are symlinks" $?
  git -C "$SCAFFOLD" check-ignore -q PRD.md && git -C "$SCAFFOLD" check-ignore -q Decisions.md; expect "PRD/Decisions symlinks are gitignored" $?
  [ "$(git -C "$SCAFFOLD" branch --show-current)" = "feat/v0.1.0" ] && [ -z "$(git -C "$SCAFFOLD" status --porcelain)" ]; expect "scaffold committed on feat/v0.1.0, tree clean" $?
  [ ! -s "$STUB_GH_LOG" ]; expect "new-demo --local makes no gh calls" $?
  OUT="$(bash "$BIN/new-demo.sh" "$NAME" --dest "$TMP/src" --local "$TEMPLATE_DIR" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && grep -q 'already applied' <<<"$OUT"; expect "new-demo is idempotent" $? "$OUT"
  bash "$BIN/new-demo.sh" "$NAME" --dest "$TMP/src" --push >/dev/null 2>&1; [ $? -ne 0 ] && ! grep -q 'pr create' "$STUB_GH_LOG"; expect "--push without an origin fails before any gh call" $?

  # pruning: only the requested optional modules (and their tests/README rows) remain
  P="$TMP/prune"; mkdir -p "$P"
  mkdir -p "$DEMO_BUILDER_STATE/pruned-demo"; printf 'Status: approved\n' > "$DEMO_BUILDER_STATE/pruned-demo/PRD.md"
  bash "$BIN/new-demo.sh" pruned-demo --dest "$P" --local "$TEMPLATE_DIR" --with maas >/dev/null 2>&1
  PD="$P/pruned-demo"
  [ "$(ls "$PD/lib/optional" 2>/dev/null | tr '\n' ' ')" = "maas.sh " ]; expect "--with maas keeps only lib/optional/maas.sh" $?
  ! grep -Eq '^# (images|relogin|image-build)\.sh:' "$PD/tests/offline/run.sh" && grep -q '^# maas\.sh:' "$PD/tests/offline/run.sh"; expect "pruned modules' offline test blocks removed, kept module's block stays" $?
  ! grep -Eq '^\| `(images|relogin|image-build)\.sh`' "$PD/README.md"; expect "pruned modules' README rows removed" $?
  ( cd "$PD" && PATH="$REAL_PATH" bash tests/offline/run.sh >/dev/null 2>&1 ); expect "pruned scaffold's own offline tests pass" $?

  # ---- 2. gate ----
  OUT="$(bash "$BIN/gate.sh" "$SCAFFOLD" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && grep -q 'GATE PASS' <<<"$OUT"; expect "gate.sh on the fresh scaffold returns 0" $? "$OUT"
  grep -q 'rdk validate' "$STUB_NPX_LOG" && grep -q 'tsc --noEmit' "$STUB_NPX_LOG" && grep -q 'playwright test --list' "$STUB_NPX_LOG"; expect "gate.sh ran rdk validate, tsc and playwright --list" $?
  [ -z "$(git -C "$SCAFFOLD" status --porcelain)" ]; expect "gate.sh left the repo untouched" $?
  cp -R "$SCAFFOLD" "$TMP/src/broken"
  printf '#!/usr/bin/env bash\nif then\n' > "$TMP/src/broken/oops.sh"
  git -C "$TMP/src/broken" add oops.sh
  OUT="$(bash "$BIN/gate.sh" "$TMP/src/broken" 2>&1)"; rc=$?
  [ "$rc" -eq 1 ] && grep -q 'GATE FAIL' <<<"$OUT"; expect "gate.sh fails on a shell syntax error" $? "$OUT"
else
  echo "note: template checkout not found at $TEMPLATE_DIR; scaffold and gate tests skipped"
fi

# ---- 3. live-steps --------------------------------------------------------------------------------------
DEMO="$TMP/demo-stub"; mk_stub_demo "$DEMO"
reset_stub_state
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context other-ctx --interval 1 2>&1)"; rc=$?
[ "$rc" -eq 2 ] && grep -q 'context mismatch' <<<"$OUT" && [ ! -f "$STUB_STATE/deploy.log" ]; expect "live-steps aborts on --context mismatch before running anything" $? "$OUT"
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --interval 1 2>&1)"; rc=$?
[ "$rc" -eq 2 ]; expect "live-steps requires --context" $? "$OUT"

reset_stub_state
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && grep -q 'ALL STEPS PASS' <<<"$OUT"; expect "live-steps passes all steps and verify" $? "$OUT"
[ "$(grep -c -- '--only' "$STUB_STATE/deploy.log")" = 3 ]; expect "live-steps ran each step with its own --only" $?

reset_stub_state; export STUB_FAIL_STEP=manifests
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && grep -q 'FAILED step: manifests' <<<"$OUT"; expect "live-steps stops at failing step 2 (exit 1, names the step)" $? "$OUT"
! grep -q -- '--only wait' "$STUB_STATE/deploy.log"; expect "live-steps did not run step 3 after the failure" $?
DIAG="$(find "$DEMO_BUILDER_STATE/stubdemo/runs" -type d -name 'diagnosis-manifests' | sort | tail -1)"
[ -n "$DIAG" ] && [ -f "$DIAG/summary.txt" ] && [ -f "$DIAG/step-tail.log" ]; expect "live-steps wrote a diagnosis bundle" $?

reset_stub_state; export STUB_IMAGEPULL_STEP=manifests
START="$(date +%s)"
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 --grace-polls 2 2>&1)"; rc=$?
ELAPSED=$(( $(date +%s) - START ))
[ "$rc" -eq 3 ] && grep -q 'ImagePullBackOff' <<<"$OUT" && grep -q 'FAILED step: manifests' <<<"$OUT"; expect "watcher detects a stub ImagePullBackOff, stops with exit 3 naming the step" $? "$OUT"
[ "$ELAPSED" -lt 20 ]; expect "watcher stopped the hanging step early (${ELAPSED}s, step would sleep 30s)" $?
DIAG="$(find "$DEMO_BUILDER_STATE/stubdemo/runs" -type d -name 'diagnosis-manifests' | sort | tail -1)"
ls "$DIAG"/describe-pods-* >/dev/null 2>&1 && grep -q 'ImagePullBackOff' "$DIAG/summary.txt"; expect "diagnosis bundle has describe output and the bad state" $?
[ "$(grep -c 'watch: pod' <<<"$OUT")" = 1 ]; expect "watcher prints a state change once, not every poll" $? "$OUT"

reset_stub_state; export STUB_HANG_STEP=preflight
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 --stuck-secs 2 2>&1)"; rc=$?
[ "$rc" -eq 4 ] && grep -q 'FAILED step: preflight' <<<"$OUT" && grep -q 'stuck' <<<"$OUT"; expect "live-steps detects a stuck step (exit 4)" $? "$OUT"

# leftovers.txt rows (template format KIND[/NAME] NAMESPACE|-): a named object in a shared namespace
mkdir -p "$DEMO/tests/live"; printf '# test\nmaassubscription/demo-sub models-as-a-service\n' > "$DEMO/tests/live/leftovers.txt"
reset_stub_state; touch "$STUB_STATE/leftover-named"
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context ctx-test --cycles 1 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && grep -q 'demo-sub' <<<"$OUT$(cat "$DEMO_BUILDER_STATE"/*/runs/*/leftovers.txt 2>/dev/null)"; expect "reliability fails on a named leftover from leftovers.txt" $? "$OUT"
reset_stub_state
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context ctx-test --cycles 1 2>&1)"; rc=$?
expect "reliability passes when the named leftover is gone" "$rc" "$OUT"
rm -f "$DEMO/tests/live/leftovers.txt"

reset_stub_state; export STUB_NO_LIST=1
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && grep -q 'no --list-steps' <<<"$OUT"; expect "live-steps explains a deploy.sh without --list-steps" $? "$OUT"

reset_stub_state; export STUB_VERIFY_FAIL=1
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && grep -q 'FAILED step: verify' <<<"$OUT"; expect "live-steps fails when verify has a FAIL row" $? "$OUT"

reset_stub_state
OUT="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 --only wait --no-verify 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ "$(grep -c -- '--only' "$STUB_STATE/deploy.log")" = 1 ]; expect "live-steps --only runs a single step" $? "$OUT"

# ---- 4. reliability -------------------------------------------------------------------------------------
reset_stub_state
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context nope --cycles 2 2>&1)"; rc=$?
[ "$rc" -eq 2 ] && [ ! -f "$STUB_STATE/deploy.log" ]; expect "reliability aborts on --context mismatch" $? "$OUT"

reset_stub_state
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context ctx-test --cycles 2 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && grep -q 'RELIABILITY PASS' <<<"$OUT"; expect "reliability 2 cycles passes on a clean stub" $? "$OUT"
RUN="$(find "$DEMO_BUILDER_STATE/stubdemo/runs" -name timings.tsv | sort | tail -1 | xargs dirname)"
[ "$(awk -F'\t' '$2=="verify"' "$RUN/timings.tsv" | wc -l | tr -d ' ')" = 2 ] && grep -q "$(printf 'redeploy')" "$RUN/timings.tsv"; expect "reliability wrote timings.tsv (2 verify rows + redeploy)" $?
grep -q '^| 3.6 | 4.22 | tested |' "$RUN/compat-row.md" && grep -q '2 cycles ok, idempotent, zero leftovers' "$RUN/compat-row.md"; expect "reliability drafted a COMPATIBILITY row" $?
grep -q 'idempotent' "$RUN/idempotency.txt"; expect "idempotency snapshot compared equal" $?

RUN="$(ls -td "$DEMO_BUILDER_STATE"/*/runs/* | head -1)"
grep -q 'helm demo revision=' "$RUN/snap-before.txt" && grep -q 'idempotent' "$RUN/idempotency.txt"; expect "idempotency passes when a redeploy adds one helm revision" $?

reset_stub_state; export STUB_HELM_BUMP=2; echo 1 > "$STUB_STATE/helm-rev"
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context ctx-test --cycles 1 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && grep -q 'FAILED phase: idempotency' <<<"$OUT" && grep -q 'helm demo revision' <<<"$OUT"; expect "idempotency fails when a redeploy jumps more than one helm revision" $? "$OUT"

reset_stub_state; export STUB_INJECT_RESTART=1
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context ctx-test --cycles 1 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && grep -q 'FAILED phase: idempotency' <<<"$OUT" && grep -q 'restarts=' <<<"$OUT"; expect "reliability detects an injected pod restart" $? "$OUT"

reset_stub_state; touch "$STUB_STATE/leftover"
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context ctx-test --cycles 1 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && grep -q 'leftovers' <<<"$OUT"; expect "reliability fails on leftover labelled resources" $? "$OUT"

reset_stub_state; export STUB_NO_LIST=1
OUT="$(bash "$BIN/reliability.sh" "$DEMO" --context ctx-test --cycles 1 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && grep -q 'no --list-steps' <<<"$OUT"; expect "reliability falls back to a single deploy without --list-steps" $? "$OUT"

# ---- 5. register ----------------------------------------------------------------------------------------
G="$TMP/git"; mkdir -p "$G"
git init -q --bare -b main "$G/demo-origin.git"
git init -q --bare -b main "$G/tk-origin.git"
DREPO="$G/registerdemo"; mkdir -p "$DREPO"
git -C "$DREPO" init -q -b main
cat > "$DREPO/demo.yaml" <<'YAML'
schemaVersion: 1
name: registerdemo
version: 0.2.0
description: Stub demo for the register tests
rhoai: {min: "3.6", max_tested: "3.6", tested: ["3.6"]}
namespaces: [reg-ns]
YAML
printf '{"name":"registerdemo","version":"0.2.0"}\n' > "$DREPO/package.json"
git -C "$DREPO" add -A; git -C "$DREPO" commit -q -m init
git -C "$DREPO" remote add origin "$G/demo-origin.git"; git -C "$DREPO" push -q origin main
TKS="$G/toolkit-seed"; mkdir -p "$TKS/lib" "$TKS/scripts" "$TKS/tests" "$TKS/.claude/skills/toolkit-ops/tests"
git -C "$TKS" init -q -b main
printf '# registry\nother|https://example.invalid/o.git|v1.0.0|%s|Other demo\n' "$(printf 'a%.0s' $(seq 1 40))" > "$TKS/lib/external-demos.conf"
for t in tests/test-lib-regressions.sh tests/test-external-model-render.sh tests/test-external-demos.sh .claude/skills/toolkit-ops/tests/run-tests.sh; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$TKS/$t"
done
cat > "$TKS/scripts/deploy-external-demo.sh" <<'STUB'
#!/usr/bin/env bash
grep -q "^$1|" lib/external-demos.conf || { echo "not registered" >&2; exit 1; }
echo "kind: ConfigMap"
STUB
git -C "$TKS" add -A; git -C "$TKS" commit -q -m seed
git -C "$TKS" remote add origin "$G/tk-origin.git"; git -C "$TKS" push -q origin main
TK="$G/toolkit"; git clone -q "$G/tk-origin.git" "$TK"
HEADSHA="$(git -C "$DREPO" rev-parse HEAD)"
: > "$STUB_GH_LOG"

OUT="$(bash "$BIN/register.sh" "$DREPO" v0.2.0 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && grep -q 'PLAN only' <<<"$OUT"; expect "register without flags prints a plan, rc 0" $? "$OUT"
[ -z "$(git -C "$DREPO" tag)" ] && [ ! -s "$STUB_GH_LOG" ] && [ "$(git -C "$DREPO" ls-remote --tags origin | wc -l | tr -d ' ')" = 0 ]; expect "register without flags made no tag, push or gh call" $?
OUT="$(bash "$BIN/register.sh" "$DREPO" v0.9.9 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && grep -q 'demo.yaml version' <<<"$OUT"; expect "register rejects a version that differs from demo.yaml" $? "$OUT"

export STUB_CI_SHA="$HEADSHA" STUB_CI_RESULT=failure
OUT="$(bash "$BIN/register.sh" "$DREPO" v0.2.0 --tag 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && [ -z "$(git -C "$DREPO" tag)" ]; expect "register --tag refuses when CI is not green" $? "$OUT"
export STUB_CI_RESULT=success
echo dirty > "$DREPO/dirty.txt"
bash "$BIN/register.sh" "$DREPO" v0.2.0 --tag >/dev/null 2>&1; [ $? -eq 1 ] && [ -z "$(git -C "$DREPO" tag)" ]; expect "register refuses a dirty demo repo" $?
rm -f "$DREPO/dirty.txt"

OUT="$(bash "$BIN/register.sh" "$DREPO" v0.2.0 --tag 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ -n "$(git -C "$DREPO" tag)" ] && [ "$(git -C "$DREPO" ls-remote --tags origin | wc -l | tr -d ' ')" = 0 ]; expect "register --tag creates only a local tag" $? "$OUT"
OUT="$(bash "$BIN/register.sh" "$DREPO" v0.2.0 --push-tag --toolkit "$TK" --pr 2>&1)"; rc=$?
expect "register --push-tag --toolkit --pr succeeds" "$rc" "$OUT"
WT="$DEMO_BUILDER_STATE/registerdemo/worktree-v0.2.0"
grep -q "^registerdemo|.*|v0.2.0|$HEADSHA|Stub demo for the register tests$" "$WT/lib/external-demos.conf" && grep -q '^other|' "$WT/lib/external-demos.conf"; expect "registry row upserted in the worktree, other rows kept" $?
[ "$(git -C "$TK" branch --show-current)" = main ] && [ -z "$(git -C "$TK" status --porcelain)" ] && ! grep -q registerdemo "$TK/lib/external-demos.conf"; expect "the toolkit main checkout was not touched" $?
git -C "$TK" show-ref --verify -q refs/heads/feat/register-registerdemo-v0.2.0; expect "worktree branch feat/register-<name>-<ver> exists" $?
grep -q 'pr create --draft' "$STUB_GH_LOG" && ! grep -q 'merge' "$STUB_GH_LOG"; expect "register opened a draft PR and never merged" $?
git -C "$G/tk-origin.git" show-ref --verify -q refs/heads/feat/register-registerdemo-v0.2.0 && [ "$(git -C "$G/tk-origin.git" rev-parse main)" = "$(git -C "$TKS" rev-parse main)" ]; expect "toolkit branch pushed, origin main unchanged" $?
bash "$BIN/register.sh" "$DREPO" v0.2.0 --toolkit "$TK" >/dev/null 2>&1; [ $? -ne 0 ]; expect "a second --toolkit run aborts instead of reusing the worktree" $?

# ---- 6. secrets -----------------------------------------------------------------------------------------
LEAK=0
grep -rqF "$FAKE_SECRET" "$DEMO_BUILDER_STATE" 2>/dev/null && LEAK=1
grep -qF "$FAKE_SECRET" "$STUB_OC_LOG" "$STUB_GH_LOG" "$STUB_NPX_LOG" 2>/dev/null && LEAK=1
grep -qF "$FAKE_SECRET" "$TMP"/stubstate/deploy.log 2>/dev/null && LEAK=1
[ "$LEAK" -eq 0 ]; expect "the fake secret is in no run log, argv log or state file" $?
OUT_ALL="$(bash "$BIN/live-steps.sh" "$DEMO" --context ctx-test --interval 1 --no-verify 2>&1)"
! grep -qF "$FAKE_SECRET" <<<"$OUT_ALL"; expect "the fake secret is not printed by live-steps" $?
! grep -rq 'cluster-abc' "$DEMO_BUILDER_STATE" 2>/dev/null; expect "the apps domain is masked in every run log" $?
grep -rq 'apps.<masked>' "$DEMO_BUILDER_STATE" 2>/dev/null; expect "masked domain placeholder present (masking was exercised)" $?
! grep -n -E 'password[=:]|passwd=|pwd=' "$BIN"/*.sh | grep -v -e 'grep ' -e 'PASSWORD|' >/dev/null 2>&1 || true

echo
echo "$PASS/$((PASS + FAIL)) passed"
[ "$FAIL" -eq 0 ]
