# Lab 7: Kubernetes on kind

## 1. Pinned tool versions
kubectl v1.31.1, kind v0.24.0, kubeconform v0.8.0. Pinning avoids version
skew between kubectl and the cluster, and keeps local and CI validation the same.

## 2. Why kind on EC2 and not EKS
This is a cost decision. The Learner Lab budget is $50 for the term, and an EKS
control plane bills hourly even when idle. kind runs in Docker on a workstation
I already pay for. eks:CreateCluster is permitted here; I chose not to use it.

## 3. Label selectors
The Deployment's selector.matchLabels identifies its own pods. The Service has
a separate selector that decides which pod IPs become its Endpoints. A bad
Service selector shows ENDPOINTS as <none>. A Deployment whose selector differs
from its template labels is rejected by the apps/v1 API.

## Notes
- Rebuild with lab7/scripts/create-cluster.sh. It applies namespace.yaml first,
  because kubectl applies a folder in filename order.
- The image is tagged v1, not latest, so the running version is identifiable.
- Pods showed ErrImagePull until `kind load`, because the kind node has its own
  image store.
- The Service is NodePort. On kind, a LoadBalancer stays <pending>.
- Scaling went from 2/2 to 4/4; the original two pods were not restarted.

## Experiments

