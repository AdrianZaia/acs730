#!/usr/bin/env bash
# Build a kubeconfig for the lab7-deployer ServiceAccount
set -euo pipefail
CONF="$HOME/.kube/lab7-deployer.conf"
NS="lab7"
cd "$(dirname "$0")/../.."

kubectl config use-context kind-acs730 >/dev/null
kubectl apply -f lab7/k8s/namespace.yaml
kubectl apply -f lab7/k8s/rbac.yaml
TOKEN="$(kubectl -n "$NS" create token lab7-deployer --duration=24h)"

kubectl config view --minify --raw > "$CONF"
chmod 600 "$CONF"
export KUBECONFIG="$CONF"
kubectl config unset users >/dev/null
kubectl config set-credentials lab7-deployer --token="$TOKEN" >/dev/null
kubectl config set-context --current --user=lab7-deployer --namespace="$NS" >/dev/null

# can-i exits 1 on "no", so "|| true" keeps the script running
for q in "patch deployments" "delete deployments" "get secrets" "create namespaces" "delete nodes"; do
  echo "can $q: $(kubectl auth can-i $q -n "$NS" 2>/dev/null || true)"
done
