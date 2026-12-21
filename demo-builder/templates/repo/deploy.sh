#!/usr/bin/env bash
# Deploy {{name}} to the cluster you are logged into. Standalone: no toolkit needed (the toolkit clones this repo at a
# pinned tag and calls this script). Thin on purpose: kustomize apply + waits, so ArgoCD can take over later.
# Usage: ./deploy.sh [--namespace NS] [--brand "Fictional name"] [--overlay default]
set -euo pipefail
cd "$(dirname "$0")"
NS="${DEMO_NAMESPACE:-{{name}}}"; BRAND="${BRAND:-Acme Bank}"; OVERLAY=default
while [ $# -gt 0 ]; do case "$1" in
  --namespace|-n) NS=$2; shift 2;; --brand) BRAND=$2; shift 2;; --overlay) OVERLAY=$2; shift 2;;
  -h|--help) sed -n '2,4p' "$0"; exit 0;; *) echo "unknown option $1" >&2; exit 1;; esac; done
oc whoami >/dev/null 2>&1 || { echo "log in first (oc login)" >&2; exit 1; }
CLUSTER_DOMAIN=$(oc get ingresses.config cluster -o jsonpath='{.spec.domain}')
mkdir -p .state && printf '%s' "$BRAND" > .state/brand
export NS BRAND CLUSTER_DOMAIN
oc get ns "$NS" >/dev/null 2>&1 || oc create ns "$NS" >/dev/null
oc label ns "$NS" app.kubernetes.io/part-of={{name}} --overwrite >/dev/null
# render overlay with an explicit variable list (never a bare envsubst)
oc kustomize "manifests/overlays/$OVERLAY" | envsubst '${NS} ${BRAND} ${CLUSTER_DOMAIN}' | oc apply -n "$NS" -f -
oc wait --for=condition=Available deploy -l app.kubernetes.io/part-of={{name}} -n "$NS" --timeout=600s
echo "deployed {{name}} to $NS (brand: $BRAND). Check: verify/verify.sh -n $NS"
