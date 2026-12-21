#!/usr/bin/env bash
# new-demo.sh - scaffold a demo repo from the rhoai-demo-template.
#
# Usage: new-demo.sh <name> [--repo OWNER/NAME] [--with maas,images,relogin,image-build]
#                    [--prd FILE] [--decisions FILE] [--dest DIR] [--template-repo OWNER/NAME]
#                    [--local TEMPLATE_DIR] [--create] [--push] [--private]
#
# Needs an approved PRD ("Status: approved" line), default $DEMO_BUILDER_STATE/<name>/PRD.md.
# With no action flag it prints the plan and changes nothing.
#   --local DIR   clone a local template checkout (no GitHub, no remote; for validation runs)
#   --create      gh repo create OWNER/NAME --template <template-repo> into DIR (default ~/rhoai-demos-src)
#   --push        push feat/v0.1.0 and open a DRAFT pull request (needs a repo with an origin)
# PRD.md and Decisions.md become symlinks to the state dir copies and are gitignored (local-only).
set -uo pipefail
# shellcheck source=_lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

usage() { sed -n '2,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

NAME=""; REPO=""; WITH=""; PRD=""; DEC=""; DEST="${DEMO_BUILDER_DEST:-$HOME/rhoai-demos-src}"
TEMPLATE_REPO="${DEMO_BUILDER_TEMPLATE:-gymnatics/rhoai-demo-template}"
LOCAL=""; CREATE=false; PUSH=false; VIS="--public"
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) [ $# -ge 2 ] || usage; REPO="$2"; shift ;;
    --with) [ $# -ge 2 ] || usage; WITH="$2"; shift ;;
    --prd) [ $# -ge 2 ] || usage; PRD="$2"; shift ;;
    --decisions) [ $# -ge 2 ] || usage; DEC="$2"; shift ;;
    --dest) [ $# -ge 2 ] || usage; DEST="$2"; shift ;;
    --template-repo) [ $# -ge 2 ] || usage; TEMPLATE_REPO="$2"; shift ;;
    --local) [ $# -ge 2 ] || usage; LOCAL="$2"; shift ;;
    --create) CREATE=true ;;
    --push) PUSH=true ;;
    --private) VIS="--private" ;;
    -h|--help) usage ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) [ -z "$NAME" ] || usage; NAME="$1" ;;
  esac
  shift
done
[ -n "$NAME" ] || usage
db_valid_name "$NAME" || db_die "invalid demo name '$NAME' (lowercase letters, digits, dashes; max 42 chars)"
db_need git yq jq
[ -z "$REPO" ] && REPO="${DEMO_BUILDER_OWNER:-gymnatics}/$NAME"
[ -z "$PRD" ] && PRD="$DB_STATE/$NAME/PRD.md"
[ -z "$DEC" ] && DEC="$DB_STATE/$NAME/Decisions.md"
if $CREATE && [ -n "$LOCAL" ]; then db_die "--create and --local are mutually exclusive"; fi

# optional modules
OPTIONAL_ALL="maas images relogin image-build"
KEEP=" $(printf '%s' "$WITH" | tr ',' ' ') "
for m in $(printf '%s' "$WITH" | tr ',' ' '); do
  case " $OPTIONAL_ALL " in *" $m "*) ;; *) db_die "unknown optional module '$m' (valid: maas,images,relogin,image-build)" ;; esac
done

db_start "$NAME" new-demo
[ -f "$PRD" ] || db_die "PRD not found: $PRD (write and approve it first)"
grep -Eqi '^[*_ ]*status[*_ ]*:[*_ ]*approved' "$PRD" || db_die "PRD is not approved: add a 'Status: approved' line after the user signs off ($PRD)"

DIR="$DEST/$NAME"
db_say "demo-builder new-demo: $NAME  (repo $REPO, dir $DIR, run log $DB_RUN_DIR)"
if ! $CREATE && [ -z "$LOCAL" ] && ! $PUSH; then
  db_say "PLAN only (no action flag): nothing was changed."
  db_say "  1. create $DIR: --create (gh repo create $REPO --template $TEMPLATE_REPO) or --local TEMPLATE_DIR"
  db_say "  2. symlink PRD.md/Decisions.md -> $DB_STATE/$NAME/ (gitignored)"
  db_say "  3. rename example-demo -> $NAME in demo.yaml (yq), package.json (jq), deploy.sh, specs, manifests; version 0.1.0"
  db_say "  4. prune optional modules not in --with (kept: ${WITH:-none})"
  db_say "  5. branch feat/v0.1.0 and one commit"
  db_say "  6. --push: push the branch and open a draft PR"
  exit 0
fi

# 1. get the repo
if [ -f "$DIR/demo.yaml" ]; then
  db_say "using existing $DIR"
elif [ -n "$LOCAL" ]; then
  [ -d "$LOCAL/.git" ] || db_die "--local: $LOCAL is not a git checkout of the template"
  mkdir -p "$DEST"
  git clone -q --no-hardlinks "$LOCAL" "$DIR" || db_die "git clone of $LOCAL failed"
  git -C "$DIR" remote remove origin 2>/dev/null || true
  db_say "cloned local template into $DIR (no remote)"
elif $CREATE; then
  db_need gh
  mkdir -p "$DEST"
  ( cd "$DEST" && gh repo create "$REPO" --template "$TEMPLATE_REPO" $VIS --clone ) || db_die "gh repo create failed"
  [ -d "$DIR" ] || db_die "expected clone at $DIR; use --dest or --repo OWNER/$NAME"
else
  db_die "$DIR does not exist; pass --create or --local DIR first"
fi
cd "$DIR" || db_die "cannot enter $DIR"

# 2. scaffold (idempotent)
if [ "$(yq '.name' demo.yaml)" = "$NAME" ] && [ "$(git branch --show-current)" = "feat/v0.1.0" ]; then
  db_say "scaffold already applied"
else
  mkdir -p "$DB_STATE/$NAME"
  [ -f "$DEC" ] || printf '# Decisions: %s\n\n' "$NAME" > "$DEC"
  for pair in "PRD.md:$PRD" "Decisions.md:$DEC"; do
    f="${pair%%:*}"; src="${pair#*:}"
    rm -f "$f"; ln -s "$src" "$f"
  done
  for p in /PRD.md /Decisions.md; do
    grep -qxF "$p" .gitignore 2>/dev/null || printf '%s\n' "$p" >> .gitignore
  done
  git check-ignore -q PRD.md && git check-ignore -q Decisions.md || db_die "PRD.md/Decisions.md are not gitignored"

  # rename example-demo everywhere except lockfiles
  while IFS= read -r f; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    case "$f" in package-lock.json) continue ;; esac
    grep -qI 'example-demo' "$f" || continue
    sed "s/example-demo/$NAME/g" "$f" > "$f.tmp.$$" && cat "$f.tmp.$$" > "$f" && rm -f "$f.tmp.$$"
  done <<EOF_FILES
$(git ls-files)
EOF_FILES
  sed "s/^DEMO_NAME=\".*\"/DEMO_NAME=\"$NAME\"/; s/^DEFAULT_NS=\".*\"/DEFAULT_NS=\"$NAME\"/" deploy.sh > deploy.sh.tmp.$$ \
    && cat deploy.sh.tmp.$$ > deploy.sh && rm -f deploy.sh.tmp.$$
  yq -i ".name = \"$NAME\" | .version = \"0.1.0\" | .namespaces = [\"$NAME\"]" demo.yaml
  jq --arg n "$NAME" '.name = $n | .version = "0.1.0"' package.json > package.json.tmp.$$ && mv package.json.tmp.$$ package.json
  if [ -f package-lock.json ]; then
    jq --arg n "$NAME" '.name = $n | .version = "0.1.0" | if .packages[""] then .packages[""].name = $n | .packages[""].version = "0.1.0" else . end' \
      package-lock.json > package-lock.json.tmp.$$ && mv package-lock.json.tmp.$$ package-lock.json
  fi

  # prune optional modules that were not requested
  for m in $OPTIONAL_ALL; do
    case "$KEEP" in *" $m "*) continue ;; esac
    rm -f "lib/optional/$m.sh"
    rm -rf "manifests/optional/$m"
    # Remove the module's block in the offline tests: from its "# <m>.sh:" marker up to the next
    # module marker or "# OPTIONAL_TESTS_END" (template contract), so the scaffold's tests pass.
    if [ -f tests/offline/run.sh ] && grep -q "^# $m\.sh:" tests/offline/run.sh; then
      awk -v mod="$m" '
        $0 ~ "^# " mod "\\.sh:" { skip = 1; next }
        skip && ($0 ~ /^# (images|maas|relogin|image-build)\.sh:/ || $0 ~ /^# OPTIONAL_TESTS_END/) { skip = 0 }
        !skip { print }
      ' tests/offline/run.sh > tests/offline/run.sh.tmp.$$ && mv tests/offline/run.sh.tmp.$$ tests/offline/run.sh
    fi
    # README "Optional modules" table row for the module, if present
    if [ -f README.md ]; then
      grep -v "^| \`$m\.sh\`" README.md > README.md.tmp.$$ && mv README.md.tmp.$$ README.md
    fi
  done
  rmdir lib/optional manifests/optional 2>/dev/null || true

  git checkout -q -b feat/v0.1.0 2>/dev/null || git checkout -q feat/v0.1.0
  git add -A
  git commit -q -m "Scaffold $NAME from rhoai-demo-template" || db_die "commit failed (git user.name/email set?)"
  db_say "scaffolded $NAME on branch feat/v0.1.0 (optional modules kept: ${WITH:-none})"
fi

# 3. push + draft PR
if $PUSH; then
  git remote get-url origin >/dev/null 2>&1 || db_die "--push needs a repo with an origin (not --local)"
  db_need gh
  db_logged "$DB_RUN_LOG" git push -u origin feat/v0.1.0 || db_die "push failed"
  db_logged "$DB_RUN_LOG" gh pr create --draft --base main --head feat/v0.1.0 \
    --title "feat: $NAME v0.1.0 scaffold" \
    --body "Scaffold from rhoai-demo-template. Draft: the build continues on this branch. PRD and Decisions stay local-only." \
    || db_die "gh pr create failed"
fi
db_say "done. next: build on feat/v0.1.0, then bin/gate.sh $DIR"
