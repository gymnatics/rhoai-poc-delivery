#!/usr/bin/env bash
# Health check: one line per check, TSV "STATUS<TAB>check<TAB>detail"; exit 1 if any FAIL. One check per proof point.
set -uo pipefail
NS="${DEMO_NAMESPACE:-{{name}}}"; [ "${1:-}" = "-n" ] && NS=$2
fail=0; r() { printf '%s\t%s\t%s\n' "$1" "$2" "$3"; [ "$1" = FAIL ] && fail=1; return 0; }
n=$(oc get deploy -n "$NS" -l app.kubernetes.io/part-of={{name}} -o jsonpath='{range .items[*]}{.status.readyReplicas}{"/"}{.spec.replicas}{" "}{end}' 2>/dev/null)
[ -n "$n" ] && ! grep -qE '(^| )(/|0/)' <<<"$n" && r PASS deployments "$n" || r FAIL deployments "${n:-none}"
# r PASS|FAIL proof-point-1 "..."   <- add one functional check per proof point
exit $fail
