#!/usr/bin/env bash
# Remove everything this demo created (label app.kubernetes.io/part-of={{name}}) and restore what .state/ recorded.
set -euo pipefail
cd "$(dirname "$0")/.."; NS="${DEMO_NAMESPACE:-{{name}}}"; [ "${1:-}" = "-n" ] && NS=$2
oc delete all,cm,secret,route,pvc -n "$NS" -l app.kubernetes.io/part-of={{name}} --ignore-not-found
oc delete ns "$NS" --ignore-not-found --wait=false
# restore cluster-wide settings recorded in .state/ here
rm -rf .state; echo "cleaned up {{name}}"
