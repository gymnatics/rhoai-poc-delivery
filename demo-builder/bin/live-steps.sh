#!/usr/bin/env bash
# live-steps.sh - run a demo's deploy steps one at a time against a cluster, with a pod/build watcher (G4).
#
# Usage: live-steps.sh <repo-dir> --context NAME [--from STEP | --only STEP] [-n NS]
#                      [--watch-ns NS1,NS2] [--stuck-secs 180] [--interval 10] [--grace-polls 2] [--no-verify]
#
# Needs `deploy.sh --list-steps` (one step per line or space separated; update the repo from the template if missing).
# Each step runs as `deploy.sh deploy --only STEP -n NS`. While it runs, every --interval seconds the watcher
# polls the namespaces for container Waiting reasons ImagePullBackOff, ErrImagePull, CrashLoopBackOff,
# CreateContainerConfigError and for Failed/Error builds, and prints state changes only. A bad state that
# persists for --grace-polls polls, a failing step, or no log/state change for --stuck-secs stops the run,
# writes a masked diagnosis bundle under <run dir>/diagnosis-<step>/ and exits non-zero naming the step:
#   exit 1 step failed (or verify failed), 3 watcher found a bad state, 4 step stuck, 2 usage/context error.
# After the last step `deploy.sh verify` runs (skip with --no-verify); every verify row must be PASS.
# Hand a diagnosis bundle to prompts/planner-diagnose.
set -uo pipefail
# shellcheck source=_lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

usage() { sed -n '2,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

REPO=""; CTX=""; FROM=""; ONLY=""; NS=""; EXTRA_NS=""; STUCK=180; INTERVAL=10; GRACE=2; VERIFY=true
while [ $# -gt 0 ]; do
  case "$1" in
    --context) [ $# -ge 2 ] || usage; CTX="$2"; shift ;;
    --from) [ $# -ge 2 ] || usage; FROM="$2"; shift ;;
    --only) [ $# -ge 2 ] || usage; ONLY="$2"; shift ;;
    -n) [ $# -ge 2 ] || usage; NS="$2"; shift ;;
    --watch-ns) [ $# -ge 2 ] || usage; EXTRA_NS="$2"; shift ;;
    --stuck-secs) [ $# -ge 2 ] || usage; STUCK="$2"; shift ;;
    --interval) [ $# -ge 2 ] || usage; INTERVAL="$2"; shift ;;
    --grace-polls) [ $# -ge 2 ] || usage; GRACE="$2"; shift ;;
    --no-verify) VERIFY=false ;;
    -h|--help) usage ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) [ -z "$REPO" ] || usage; REPO="$1" ;;
  esac
  shift
done
[ -n "$REPO" ] && [ -d "$REPO" ] || usage
[ -z "$FROM" ] || [ -z "$ONLY" ] || { echo "--from and --only are exclusive" >&2; usage; }
REPO="$(cd "$REPO" && pwd)"
[ -f "$REPO/deploy.sh" ] && [ -f "$REPO/demo.yaml" ] || db_die "$REPO is not a demo repo (deploy.sh/demo.yaml missing)"
db_need yq jq
db_require_context "$CTX"
NAME="$(db_demo_name "$REPO")"
[ -n "$NS" ] || NS="$(yq '.namespaces[0]' "$REPO/demo.yaml")"
WATCH_NS="$NS $(printf '%s' "$EXTRA_NS" | tr ',' ' ')"
db_start "$NAME" live-steps

# steps
STEPS_RAW="$(cd "$REPO" && bash deploy.sh --list-steps 2>/dev/null)" || STEPS_RAW=""
STEPS="$(printf '%s\n' "$STEPS_RAW" | tr -s ' \t' '\n\n' | grep -v '^$' || true)"
[ -n "$STEPS" ] || db_die "deploy.sh has no --list-steps; update deploy.sh from the template (rhoai-demo-template)"
if [ -n "$ONLY$FROM" ]; then
  want="${ONLY:-$FROM}"
  db_has_line "$STEPS" "$want" || db_die "unknown step '$want' (steps: $(printf '%s' "$STEPS" | tr '\n' ' '))"
fi
TOTAL="$(printf '%s\n' "$STEPS" | wc -l | tr -d ' ')"

BAD_REASONS='["ImagePullBackOff","ErrImagePull","CrashLoopBackOff","CreateContainerConfigError"]'
poll_bad() {
  local ns
  for ns in $WATCH_NS; do
    oc get pods -n "$ns" -o json 2>/dev/null | jq -r --arg ns "$ns" --argjson bad "$BAD_REASONS" '
      .items[]? | .metadata.name as $p
      | ((.status.containerStatuses // []) + (.status.initContainerStatuses // []))[]
      | select((.state.waiting.reason // "") as $r | $bad | index($r))
      | "pod \($ns)/\($p) \(.name) \(.state.waiting.reason)"' 2>/dev/null
    oc get builds -n "$ns" -o json 2>/dev/null | jq -r --arg ns "$ns" '
      .items[]? | select(.status.phase == "Failed" or .status.phase == "Error")
      | "build \($ns)/\(.metadata.name) \(.status.phase) \(.status.reason // "")"' 2>/dev/null
  done | sort
}

diagnose() { # STEP REASON SNAPSHOT
  local step="$1" d ns kind ref a ns2 nm
  d="$DB_RUN_DIR/diagnosis-$step"; mkdir -p "$d"
  { echo "step: $step"; echo "reason: $2"; echo "namespaces: $WATCH_NS"; printf 'bad states:\n%s\n' "$3"; } | db_mask > "$d/summary.txt"
  [ ! -f "$DB_RUN_DIR/step-$step.log" ] || tail -n 200 "$DB_RUN_DIR/step-$step.log" > "$d/step-tail.log"
  for ns in $WATCH_NS; do
    db_quiet "$d/pods-$ns.txt" oc get pods -n "$ns" -o wide
    db_quiet "$d/describe-pods-$ns.txt" oc describe pods -n "$ns"
    db_quiet "$d/events-$ns.txt" oc get events -n "$ns" --sort-by=.lastTimestamp
    db_quiet "$d/builds-$ns.txt" oc get builds -n "$ns"
  done
  while read -r kind ref a _; do
    [ -n "$kind" ] || continue
    ns2="${ref%%/*}"; nm="${ref#*/}"
    if [ "$kind" = pod ]; then
      db_quiet "$d/logs-$nm-$a.txt" oc logs -n "$ns2" "$nm" -c "$a" --tail=100
      db_quiet "$d/logs-$nm-$a-previous.txt" oc logs -n "$ns2" "$nm" -c "$a" --previous --tail=100
    else
      db_quiet "$d/build-$nm.txt" oc describe "build/$nm" -n "$ns2"
      db_quiet "$d/build-$nm-logs.txt" oc logs "build/$nm" -n "$ns2" --tail=100
    fi
  done <<EOF_SNAP
$3
EOF_SNAP
  db_say "diagnosis bundle (masked): $d"
}

PID=""
stop_child() {
  [ -z "$PID" ] || { pkill -P "$PID" 2>/dev/null; kill "$PID" 2>/dev/null; wait "$PID" 2>/dev/null; }
  PID=""
}
fail() { # STEP RC REASON SNAPSHOT
  stop_child
  diagnose "$1" "$3" "$4"
  db_say "FAILED step: $1 ($3). Next: give the bundle and the step log to prompts/planner-diagnose."
  exit "$2"
}

run_step() {
  local step="$1" raw="$DB_RUN_DIR/step-$1.raw" log="$DB_RUN_DIR/step-$1.log"
  local snap prev="" last_bad="" streak=0 t0 last_change size lastsize=0 rc line
  t0="$(date +%s)"; last_change="$t0"
  : > "$raw"; chmod 600 "$raw"
  ( cd "$REPO" && exec bash deploy.sh deploy --only "$step" -n "$NS" ) >"$raw" 2>&1 &
  PID=$!
  while kill -0 "$PID" 2>/dev/null; do
    sleep "$INTERVAL"
    snap="$(poll_bad)"
    if [ "$snap" != "$prev" ]; then
      last_change="$(date +%s)"
      while IFS= read -r line; do [ -n "$line" ] && ! db_has_line "$prev" "$line" && db_say "  watch: $line"; done <<EOF_NEW
$snap
EOF_NEW
      while IFS= read -r line; do [ -n "$line" ] && ! db_has_line "$snap" "$line" && db_say "  watch: cleared: $line"; done <<EOF_OLD
$prev
EOF_OLD
      prev="$snap"
    fi
    if [ -n "$snap" ]; then
      if [ "$snap" = "$last_bad" ]; then streak=$((streak + 1)); else streak=1; fi
      last_bad="$snap"
      if [ "$streak" -ge "$GRACE" ]; then
        db_mask < "$raw" > "$log"; rm -f "$raw"
        fail "$step" 3 "watcher: bad pod/build state persisted for $streak polls" "$snap"
      fi
    else
      streak=0; last_bad=""
    fi
    size="$(wc -c < "$raw" | tr -d ' ')"
    if [ "$size" != "$lastsize" ]; then lastsize="$size"; last_change="$(date +%s)"; fi
    if [ $(( $(date +%s) - last_change )) -ge "$STUCK" ]; then
      db_mask < "$raw" > "$log"; rm -f "$raw"
      fail "$step" 4 "stuck: no log output or state change for ${STUCK}s" "$snap"
    fi
  done
  wait "$PID"; rc=$?; PID=""
  db_mask < "$raw" > "$log"; rm -f "$raw"
  if [ "$rc" -ne 0 ]; then
    db_say "  last output of $step:"; tail -n 15 "$log" | sed 's/^/    /' | tee -a "$DB_RUN_LOG"
    fail "$step" 1 "step exited with status $rc" "$(poll_bad)"
  fi
  snap="$(poll_bad)"
  [ -z "$snap" ] || fail "$step" 3 "watcher: bad pod/build state after the step finished" "$snap"
  db_say "  step $step: PASS ($(( $(date +%s) - t0 ))s)"
}

trap 'stop_child; db_cleanup' EXIT
trap 'stop_child; db_cleanup; exit 130' INT TERM
db_say "live-steps: $NAME  namespaces: $WATCH_NS  steps: $(printf '%s' "$STEPS" | tr '\n' ' ') (run dir $DB_RUN_DIR)"
i=0; started=false
for s in $STEPS; do
  i=$((i + 1))
  if [ -n "$ONLY" ]; then [ "$s" = "$ONLY" ] || continue; fi
  if [ -n "$FROM" ] && ! $started; then [ "$s" = "$FROM" ] || continue; fi
  started=true
  db_say "step $i/$TOTAL: $s"
  run_step "$s"
done

if $VERIFY; then
  db_say "verify"
  VOUT="$DB_RUN_DIR/verify.tsv"; : > "$VOUT"
  ( cd "$REPO" && TOOLKIT_OPS_RESULTS="$VOUT" bash deploy.sh verify -n "$NS" ) 2>&1 | db_mask >> "$DB_RUN_DIR/verify.log"
  vrc="${PIPESTATUS[0]}"
  nrows="$(wc -l < "$VOUT" | tr -d ' ')"
  nfail="$(awk -F'\t' '$3=="FAIL"' "$VOUT" | wc -l | tr -d ' ')"
  nbad="$(awk -F'\t' '$3!="PASS"' "$VOUT" | wc -l | tr -d ' ')"
  db_mask < "$VOUT" | awk -F'\t' '{printf "  %-5s %s/%s %s\n", $3, $1, $2, $4}' | tee -a "$DB_RUN_LOG"
  if [ "$vrc" -ne 0 ] || [ "$nfail" -gt 0 ]; then fail verify 1 "verify exit $vrc, $nfail FAIL row(s)" ""; fi
  [ "$nrows" -gt 0 ] || fail verify 1 "verify produced no rows" ""
  [ "$nbad" -eq 0 ] || db_warn "verify has $nbad non-PASS row(s) (WARN/SKIP); G4 wants all PASS"
fi
if $VERIFY; then db_say "ALL STEPS PASS (verify included)"; else db_say "ALL STEPS PASS (verify skipped)"; fi
exit 0
