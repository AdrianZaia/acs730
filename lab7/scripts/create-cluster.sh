#!/usr/bin/env bash
# Rebuild the Lab 7 kind cluster from nothing. Run from the repo root.
set -euo pipefail
CLUSTER="acs730"
NS="lab7"
TAG="${1:-v1}"
cd "$(dirname "$0")/../.."

if kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
  kind delete cluster --name "$CLUSTER"
fi
kind create cluster --config lab7/kind-cluster.yaml
docker build -t "acs730-lab4:$TAG" lab4/
kind load docker-image "acs730-lab4:$TAG" --name "$CLUSTER"

# Namespace first: kubectl applies a folder in filename order
kubectl apply -f lab7/k8s/namespace.yaml
kubectl apply -f lab7/k8s/
kubectl -n "$NS" rollout status deployment/acs730-lab4 --timeout=120s

if [ -x lab7/scripts/mint-deployer-kubeconfig.sh ]; then
  ./lab7/scripts/mint-deployer-kubeconfig.sh
fi
