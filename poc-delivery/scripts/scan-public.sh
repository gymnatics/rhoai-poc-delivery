#!/usr/bin/env bash
# Pre-push scan for public repos: customer/cluster names, credentials, personal paths, real email domains.
# The blocklist lives OUTSIDE the repo (default ~/.config/poc-delivery/blocklist.txt, one regex per line) so publishing
# the scanner never publishes the customer names it looks for.
# Usage: bash scan-public.sh [repo-dir]       exit 1 if anything is found in tracked or staged files
set -uo pipefail
REPO="${1:-.}"; BL="${POC_BLOCKLIST:-$HOME/.config/poc-delivery/blocklist.txt}"
cd "$REPO" || exit 2
pat='sk-oai-[A-Za-z0-9_-]{20,}|eyJ[A-Za-z0-9_-]{30,}\.|sha256~[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|PRIVATE KEY|/Users/[a-z]+/|@(gmail|outlook|yahoo)\.com'
[ -f "$BL" ] && pat="$pat|$(grep -v '^\s*#' "$BL" | grep -v '^\s*$' | paste -sd'|' -)"
# the scanner's own pattern line is excluded (it would match itself)
hits=$(git grep -nIiE "$pat" -- . ':!*.lock' ':!*scan-public.sh' 2>/dev/null | grep -v FORGED; git diff --cached -U0 -- . ':!*scan-public.sh' | grep -E '^\+' | grep -v '^+++' | grep -iE "$pat" | grep -v FORGED)
if [ -n "$hits" ]; then echo "$hits" | cut -c1-160; echo "scan: FOUND matches (see above)" >&2; exit 1; fi
echo "scan: clean${BL:+ (blocklist: $( [ -f "$BL" ] && wc -l <"$BL" | tr -d ' ' || echo 0) patterns)}"
