#!/usr/bin/env bash
# register.sh - tag a demo release and prepare its toolkit registry entry (G6/G7). Never merges anything.
#
# Usage: register.sh <demo-repo> <vX.Y.Z> [--tag] [--push-tag] [--toolkit DIR] [--pr]
#
# Always (read-only): demo repo is on main and clean, demo.yaml/package.json version equals the tag,
#   the tag name is valid. With any action flag also: the latest CI run on main for HEAD succeeded (gh).
#   --tag         create the annotated tag locally (HEAD of main)
#   --push-tag    push that tag to origin (the toolkit pins the tag + commit SHA, so it must be public)
#   --toolkit DIR build the registry change in a NEW git worktree of the toolkit checkout DIR
#                 (git worktree add ... -b feat/register-<name>-<vX.Y.Z> origin/main; DIR itself is untouched),
#                 upsert the row in lib/external-demos.conf, run the toolkit offline tests
#                 (test-lib-regressions, test-external-model-render, test-external-demos, toolkit-ops run-tests),
#                 `deploy-external-demo.sh <name> --dry-run`, a leak grep over the diff, then commit.
#                 Needs the tag to exist on origin.
#   --pr          push the worktree branch and open a DRAFT pull request (implies --toolkit; default checkout
#                 is $DEMO_BUILDER_TOOLKIT or ~/Openshift-installation)
# With no action flag the script prints the plan and changes nothing.
set -uo pipefail
# shellcheck source=_lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

usage() { sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

REPO=""; VER=""; TAG=false; PUSHTAG=false; TK=""; PR=false
while [ $# -gt 0 ]; do
  case "$1" in
    --tag) TAG=true ;;
    --push-tag) PUSHTAG=true ;;
    --toolkit) [ $# -ge 2 ] || usage; TK="$2"; shift ;;
    --pr) PR=true ;;
    -h|--help) usage ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) if [ -z "$REPO" ]; then REPO="$1"; elif [ -z "$VER" ]; then VER="$1"; else usage; fi ;;
  esac
  shift
done
[ -n "$REPO" ] && [ -n "$VER" ] && [ -d "$REPO" ] || usage
grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$' <<<"$VER" || db_die "version must look like v1.2.3, got '$VER'"
$PR && [ -z "$TK" ] && TK="${DEMO_BUILDER_TOOLKIT:-$HOME/Openshift-installation}"
db_need git yq jq
REPO="$(cd "$REPO" && pwd)"
[ -f "$REPO/demo.yaml" ] || db_die "$REPO/demo.yaml not found"
NAME="$(db_demo_name "$REPO")"
db_valid_name "$NAME" || db_die "demo.yaml name '$NAME' is not a valid registry name"
db_start "$NAME" register
ACTION=false; { $TAG || $PUSHTAG || [ -n "$TK" ] || $PR; } && ACTION=true
g() { git -C "$REPO" "$@"; }

PROBLEMS=0
problem() { db_say "  CHECK FAILED: $*"; PROBLEMS=$((PROBLEMS + 1)); }
db_say "register: $NAME $VER  (demo repo $REPO, run dir $DB_RUN_DIR)"

[ "$(g rev-parse --abbrev-ref HEAD 2>/dev/null)" = main ] || problem "demo repo is not on main"
[ -z "$(g status --porcelain 2>/dev/null)" ] || problem "demo repo has uncommitted changes"
[ "$(yq '.version' "$REPO/demo.yaml")" = "${VER#v}" ] || problem "demo.yaml version is '$(yq '.version' "$REPO/demo.yaml")', expected ${VER#v}"
if [ -f "$REPO/package.json" ]; then
  [ "$(jq -r '.version' "$REPO/package.json")" = "${VER#v}" ] || problem "package.json version differs from ${VER#v}"
fi
HEAD_SHA="$(g rev-parse HEAD 2>/dev/null)"

URL="$(g remote get-url origin 2>/dev/null || true)"
case "$URL" in
  *://*@*) problem "origin URL contains credentials; fix the remote" ; URL="" ;;
  git@github.com:*) URL="https://github.com/${URL#git@github.com:}" ;;
esac
[ -n "$URL" ] || problem "no usable origin URL"
case "$URL" in *.git) ;; *) URL="$URL.git" ;; esac

TAG_SHA="$(g rev-parse -q --verify "refs/tags/$VER^{commit}" 2>/dev/null || true)"
if [ -n "$TAG_SHA" ] && [ "$TAG_SHA" != "$HEAD_SHA" ]; then problem "tag $VER exists but points at $TAG_SHA, not HEAD $HEAD_SHA"; fi

if $ACTION; then
  db_need gh
  ci="$(cd "$REPO" && gh run list --branch main --limit 1 --json conclusion,headSha 2>/dev/null | jq -r '.[0] | "\(.headSha) \(.conclusion)"' 2>/dev/null)"
  if [ "$ci" != "$HEAD_SHA success" ]; then problem "latest CI run on main is not a success for HEAD (got '${ci:-none}')"; fi
fi
[ "$PROBLEMS" -eq 0 ] || { db_say "register: $PROBLEMS check(s) failed; nothing was changed"; exit 1; }

if ! $ACTION; then
  db_say "PLAN only (no action flag): nothing was changed. Checks passed."
  db_say "  --tag        git tag -a $VER at ${HEAD_SHA}"
  db_say "  --push-tag   git push origin $VER"
  db_say "  --toolkit D  worktree feat/register-$NAME-$VER in D: registry row $NAME|$URL|$VER|<sha>|<desc>, 4 offline tests, deploy-external-demo --dry-run, leak grep, commit"
  db_say "  --pr         push the toolkit branch, open a DRAFT PR (never merged here)"
  exit 0
fi

if $TAG; then
  if [ -n "$TAG_SHA" ]; then db_say "tag $VER already exists at HEAD"
  else db_logged "$DB_RUN_LOG" git -C "$REPO" tag -a "$VER" -m "$NAME $VER" || db_die "git tag failed"; TAG_SHA="$HEAD_SHA"; fi
fi
if $PUSHTAG; then
  [ -n "$TAG_SHA" ] || db_die "--push-tag: tag $VER does not exist (use --tag)"
  db_logged "$DB_RUN_LOG" git -C "$REPO" push origin "refs/tags/$VER" || db_die "tag push failed"
fi
[ -n "$TK" ] || { db_say "done (no toolkit step requested)"; exit 0; }

# ---- toolkit worktree ----
[ -n "$TAG_SHA" ] || db_die "toolkit step needs tag $VER to exist (run with --tag)"
[ -d "$TK/.git" ] || [ -f "$TK/.git" ] || db_die "--toolkit: $TK is not a git checkout"
remote_sha="$(git -C "$REPO" ls-remote origin "refs/tags/$VER^{}" "refs/tags/$VER" 2>/dev/null | tail -n 1 | cut -f1)"
[ "$remote_sha" = "$TAG_SHA" ] || [ "$(git -C "$REPO" ls-remote origin "refs/tags/$VER" 2>/dev/null | cut -f1)" = "$TAG_SHA" ] \
  || db_die "tag $VER is not on origin yet (use --push-tag); the toolkit pins a published tag"

DESC="$(yq '.description' "$REPO/demo.yaml" | tr '\n' ' ' | tr '|' '-' | tr -d '\\' | cut -c1-140 | sed 's/[[:space:]]*$//')"
if grep -Eiq 'password|secret|token|credential' <<<"$DESC"; then db_die "demo.yaml description contains credential wording; the registry hook rejects it, reword it"; fi
ROW="$NAME|$URL|$VER|$TAG_SHA|$DESC"
BR="feat/register-$NAME-$VER"
WT="$DB_STATE/$NAME/worktree-$VER"
[ ! -e "$WT" ] || db_die "worktree path exists: $WT (remove with: git -C $TK worktree remove $WT)"
db_logged "$DB_RUN_LOG" git -C "$TK" fetch -q origin main || db_die "fetch of toolkit origin/main failed"
mkdir -p "$DB_STATE/$NAME"
db_logged "$DB_RUN_LOG" git -C "$TK" worktree add "$WT" -b "$BR" origin/main || db_die "git worktree add failed (branch $BR may exist)"
cd "$WT" || exit 1
CONF="lib/external-demos.conf"
[ -f "$CONF" ] || db_die "$CONF missing in the toolkit worktree"
NAME_="$NAME" ROW="$ROW" awk -F'|' 'BEGIN{row=ENVIRON["ROW"]} /^#/ {print; next} $1==ENVIRON["NAME_"] {print row; d=1; next} {print} END{if(!d) print row}' \
  "$CONF" > "$CONF.new" && mv "$CONF.new" "$CONF"
db_say "registry row: $NAME|<url>|$VER|$TAG_SHA|<desc>"

FAILED=0
run_test() { # LABEL CMD...
  local label="$1"; shift
  if db_quiet "$DB_RUN_DIR/toolkit-$label.log" env KUBECONFIG=/dev/null "$@"; then db_say "  toolkit test PASS: $label"
  else db_say "  toolkit test FAIL: $label (see $DB_RUN_DIR/toolkit-$label.log)"; FAILED=1; fi
}
run_test lib-regressions bash tests/test-lib-regressions.sh
run_test external-model-render bash tests/test-external-model-render.sh
run_test external-demos bash tests/test-external-demos.sh
run_test toolkit-ops bash .claude/skills/toolkit-ops/tests/run-tests.sh
REG="$DB_RUN_DIR/registration.yaml"
KUBECONFIG=/dev/null bash scripts/deploy-external-demo.sh "$NAME" --dry-run --rhoai-version "$(yq '.rhoai.max_tested' "$REPO/demo.yaml")" > "$REG" 2> "$DB_RUN_DIR/toolkit-dry-run.err"
drc=$?
db_mask < "$DB_RUN_DIR/toolkit-dry-run.err" > "$DB_RUN_DIR/toolkit-dry-run.log"; rm -f "$DB_RUN_DIR/toolkit-dry-run.err"
if [ "$drc" -eq 0 ]; then
  db_say "  deploy-external-demo --dry-run PASS (registration ConfigMap: $REG)"
else
  db_say "  deploy-external-demo --dry-run FAIL (see $DB_RUN_DIR/toolkit-dry-run.log)"; FAILED=1
fi
leaks="$(git diff -U0 | grep -E '^\+' | grep -v '^+++' | grep -E 'apps\.[a-z0-9-]+\.[a-z0-9.-]+|api\.[a-z0-9-]+\.[a-z0-9.-]+:6443|sha256~|AKIA[0-9A-Z]{16}|eyJ[A-Za-z0-9_-]{20,}|BEGIN [A-Z ]*PRIVATE[ ]KEY|/Users/[a-z]+/' | grep -v 'apps\.example\.com' || true)"
if [ -n "$leaks" ]; then db_say "  leak grep FAIL: the diff contains cluster hostnames or credential-looking strings"; FAILED=1
else db_say "  leak grep PASS"; fi
[ "$FAILED" -eq 0 ] || db_die "toolkit checks failed; the worktree is left at $WT for inspection (nothing committed)"

git add "$CONF"
MSG="Register $NAME $VER in the external demo registry"
[ -z "${DEMO_BUILDER_COMMIT_TRAILER:-}" ] || MSG="$MSG

$DEMO_BUILDER_COMMIT_TRAILER"
db_logged "$DB_RUN_LOG" git commit -q -m "$MSG" || db_die "commit failed (pre-commit hook? fix the cause, never bypass it); worktree: $WT"
db_say "committed on $BR in $WT"

if $PR; then
  db_need gh
  BODY="$DB_RUN_DIR/pr-body.md"
  {
    echo "Registers external demo \`$NAME\` at \`$VER\` (commit \`$TAG_SHA\`) in lib/external-demos.conf."
    echo
    echo "Checked offline before opening: test-lib-regressions, test-external-model-render, test-external-demos, toolkit-ops run-tests, deploy-external-demo.sh $NAME --dry-run, and a leak grep over the diff."
    echo
    echo "Draft: run the live \`deploy-external-demo.sh $NAME --verify\` and add the tracker/docs rows before merging."
  } > "$BODY"
  db_logged "$DB_RUN_LOG" git push -u origin "$BR" || db_die "push of $BR failed"
  db_logged "$DB_RUN_LOG" gh pr create --draft --base main --head "$BR" --title "Register $NAME $VER" --body-file "$BODY" || db_die "gh pr create failed"
fi
db_say "done. worktree: $WT (remove later with: git -C $TK worktree remove $WT). The PR is never merged by this script."
