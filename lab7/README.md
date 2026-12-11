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

## 4. Why a GitHub-hosted runner cannot reach the cluster
This is about reachability, not permissions. The kind API server listens on
127.0.0.1 on my EC2 workstation, with no public address or DNS name, so no token
would let GitHub's machine connect. A self-hosted runner polls GitHub outbound
and deploys locally. lab7-ci only reads files, so ubuntu-latest is fine for it.

## 5. Self-hosted runner risk
The runner executes the triggering commit's workflow on my machine, as my user,
with its instance profile. A fork pull request trigger would run a stranger's
code there. Mitigations: deploy only on push to main (or manual dispatch),
approval required for external contributors, a scoped ServiceAccount, and
removing the runner after the lab.

Residual risk: anyone who can push to main, including someone with stolen
credentials, can still run any code as ec2-user with docker access (effectively
root) and the LabRole profile. A throwaway runner on a separate machine would
reduce this.

## Deployer permissions and rollout
- lab7-deployer can patch deployments, but cannot delete them, read secrets,
  create namespaces or delete nodes. ConfigMaps are normal deploy changes;
  Secrets are credentials. Pods still get APP_TOKEN because the kubelet
  resolves it.
- rollout status is its own step so a stuck rollout fails the job. Without it,
  the job could pass once the API merely accepted the change.
- Rollback: I broke the probe path (readiness and liveness). The new pod stayed
  0/1 and restarted while the old pods kept serving. rollout undo --to-revision
  restored the good template. I still had to fix main, or the next deploy would
  reapply the break.

## Experiments
### Remove the patch permission
Prediction: the deploy fails with Forbidden when changing the Deployment.
Result: it failed at "Apply the manifests": lab7-deployer cannot patch
deployments. Restoring that one verb made it green, without cluster-admin.

### Test the trigger
Prediction: a pull request runs lab7-ci but not lab7-deploy.
Result: lab7-ci/validate ran and lab7-deploy did not. Untrusted pull request
code therefore does not reach my workstation through the deploy workflow.
