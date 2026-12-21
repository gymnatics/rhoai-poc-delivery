#!/usr/bin/env bash
# Package a PoC into ../presenter-kit/: <slug>-kit.zip (presenter: run sheet, scripts, notebooks, reports, videos) and
# <slug>-team.zip (whole working folder). Neither contains secrets/, .git, dependencies or caches; the build fails if it would.
# Usage: bash scripts/make-presenter-kit.sh [extra folders for the kit...]
set -euo pipefail
D="$(cd "$(dirname "$0")/.." && pwd)"; source "$D/poc.env"
OUT="$(dirname "$D")/presenter-kit"; NAME="$POC_SLUG"
KIT_ITEMS=(RUN-THROUGH.html scripts notebooks data reports manifests runbooks app portal "$@")
rm -rf "$OUT/$NAME"; mkdir -p "$OUT/$NAME/recordings/out" "$OUT/$NAME/secrets"
for p in "${KIT_ITEMS[@]}" poc.env logins.tsv *.md; do [ -e "$D/$p" ] && cp -R "$D/$p" "$OUT/$NAME/"; done
cp "$D"/recordings/out/*.mp4 "$OUT/$NAME/recordings/out/" 2>/dev/null || true
find "$OUT/$NAME" \( -name __pycache__ -o -name .DS_Store -o -name .git \) -prune -exec rm -rf {} +
rm -f "$OUT/$NAME-kit.zip"; (cd "$OUT" && zip -qr "$NAME-kit.zip" "$NAME"); rm -rf "$OUT/$NAME"
TEAM="$OUT/$NAME-team.zip"; rm -f "$TEAM"
(cd "$(dirname "$D")" && zip -qr "$TEAM" "$(basename "$D")" -x "*/secrets/*" "*/node_modules/*" "*/__pycache__/*" "*/.git/*" "*.DS_Store")
for z in "$OUT/$NAME-kit.zip" "$TEAM"; do
  if unzip -l "$z" | grep -E "secrets/.+|/\.git/"; then echo "ERROR: secrets or .git in $z" >&2; exit 1; fi
  echo "$(basename "$z"): $(du -h "$z" | cut -f1)"
done
