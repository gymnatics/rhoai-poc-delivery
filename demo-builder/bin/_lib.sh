# shellcheck shell=bash
# Shared helpers for the demo-builder bin/ scripts. Sourced, never executed.
# bash 3.2 compatible (no mapfile, no associative arrays).
#
# Rules enforced here:
#   - secrets are never taken on argv and never printed: output and logs go through db_mask,
#     which hides the apps domain, bearer/JWT-looking tokens, the active context name and the
#     values of environment variables whose names look like credentials;
#   - logs live under ${DEMO_BUILDER_STATE:-$HOME/.local/state/demo-builder}/<name>/runs/<timestamp>/;
#   - cluster scripts call db_require_context and abort unless it equals `oc config current-context`.

DB_STATE="${DEMO_BUILDER_STATE:-$HOME/.local/state/demo-builder}"
DB_MASK_FILE=""
DB_RUN_DIR=""
DB_RUN_LOG=""

db_die() { printf 'ERROR: %s\n' "$*" | db_mask >&2; exit "${DB_RC:-1}"; }
db_warn() { printf 'WARN: %s\n' "$*" | db_mask >&2; }

db_need() {
  local c
  for c in "$@"; do command -v "$c" >/dev/null 2>&1 || db_die "required command not found: $c"; done
}

db_sed_escape() { printf '%s' "$1" | sed 's/[][\.*^$/]/\\&/g'; }

# db_mask_add LITERAL: also hide this literal string (ignored when shorter than 4 chars).
db_mask_add() {
  [ "${#1}" -ge 4 ] || return 0
  [ -n "$DB_MASK_FILE" ] || db_init_mask
  printf 's/%s/<masked>/g\n' "$(db_sed_escape "$1")" >> "$DB_MASK_FILE"
}

db_init_mask() {
  [ -z "$DB_MASK_FILE" ] || return 0
  DB_MASK_FILE="$(mktemp "${TMPDIR:-/tmp}/db-mask.XXXXXX")"
  chmod 600 "$DB_MASK_FILE"
  {
    echo 's/apps\.[A-Za-z0-9_-]*\.[A-Za-z0-9._-]*/apps.<masked>/g'
    echo 's/sha256~[A-Za-z0-9_-]*/sha256~<masked>/g'
    echo 's/eyJ[A-Za-z0-9_-]\{20,\}\(\.[A-Za-z0-9_-]*\)*/<jwt-masked>/g'
    echo 's/Bearer [A-Za-z0-9._~+\/=-]\{12,\}/Bearer <masked>/g'
  } > "$DB_MASK_FILE"
  local line v
  while IFS= read -r line; do
    v="${line#*=}"
    [ "${#v}" -ge 6 ] || continue
    printf 's/%s/<masked>/g\n' "$(db_sed_escape "$v")" >> "$DB_MASK_FILE"
  done <<EOF_ENV
$(env | grep -E '^[A-Za-z0-9_]*(PASSWORD|PASSWD|TOKEN|SECRET|CREDENTIAL|API_KEY)[A-Za-z0-9_]*=' || true)
EOF_ENV
}

db_mask() {
  [ -n "$DB_MASK_FILE" ] || db_init_mask
  sed -f "$DB_MASK_FILE"
}

db_cleanup() { [ -z "$DB_MASK_FILE" ] || rm -f "$DB_MASK_FILE"; }

# db_start NAME SCRIPT: create the run directory and the run log.
db_start() {
  db_init_mask
  trap db_cleanup EXIT
  DB_RUN_DIR="$DB_STATE/$1/runs/$(date +%Y%m%d-%H%M%S)-$$"
  mkdir -p "$DB_RUN_DIR"
  chmod 700 "$DB_STATE" "$DB_STATE/$1" "$DB_RUN_DIR" 2>/dev/null || true
  DB_RUN_LOG="$DB_RUN_DIR/$2.log"
  : > "$DB_RUN_LOG"
}

# db_say TEXT...: print (masked) and append to the run log.
db_say() {
  if [ -n "$DB_RUN_LOG" ]; then printf '%s\n' "$*" | db_mask | tee -a "$DB_RUN_LOG"
  else printf '%s\n' "$*" | db_mask; fi
}

# db_logged LOGFILE CMD...: run a command, masked output to stdout and LOGFILE, return its status.
db_logged() {
  local lf="$1"; shift
  printf '$ %s\n' "$*" | db_mask >> "$lf"
  "$@" 2>&1 | db_mask | tee -a "$lf"
  return "${PIPESTATUS[0]}"
}

# db_quiet LOGFILE CMD...: like db_logged but output only goes to the log.
db_quiet() {
  local lf="$1"; shift
  printf '$ %s\n' "$*" | db_mask >> "$lf"
  "$@" 2>&1 | db_mask >> "$lf"
  return "${PIPESTATUS[0]}"
}

db_valid_name() { grep -Eq '^[a-z0-9]([a-z0-9-]{0,40}[a-z0-9])?$' <<<"$1"; }

db_require_context() {
  local want="$1" cur
  if [ -z "$want" ]; then DB_RC=2 db_die "--context NAME is required (cluster scripts never use an implicit context)"; fi
  db_need oc
  cur="$(oc config current-context 2>/dev/null || true)"
  db_mask_add "$cur"; db_mask_add "$want"
  [ "$cur" = "$want" ] || DB_RC=2 db_die "context mismatch: --context is '$want' but oc current-context is '${cur:-none}'; switch first with: oc config use-context <name>"
}

# db_demo_name REPO: name from demo.yaml.
db_demo_name() { yq '.name' "$1/demo.yaml" 2>/dev/null; }

# db_has_line TEXT LINE: LINE is one whole line of TEXT (literal match).
db_has_line() { case $'\n'"$1"$'\n' in *$'\n'"$2"$'\n'*) return 0 ;; esac; return 1; }
