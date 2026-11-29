# Assignment 2: Ansible Role, SSM Pipeline, and Golden AMI

## 1. Introduction
This assignment configures a web server two ways and compares them. The first is Terraform provisioning followed by an Ansible role that runs from a GitHub Actions pipeline. The second is a Packer-built golden AMI with nginx baked in. The role is idempotent, discovers hosts through a dynamic inventory, and reaches instances over AWS Systems Manager with no inbound SSH. I measured the time from launch to the first HTTP 200 for both approaches and used those numbers to compare them.

## 2. Dynamic inventory
`ansible/inventory/aws_ec2.yml` uses the `amazon.aws.aws_ec2` plugin. It filters on the tags `Project=assignment2` and `Flow=ansible` and on running state, names hosts by instance ID, and builds groups from the `Role` tag (`role_web`). There is no manually maintained host list. Output: `evidence/inventory-graph.txt`.

Collections are pinned in `ansible/requirements.yml` (`amazon.aws` 8.2.1, `community.aws` 8.0.0) so the workstation and the pipeline run identical versions. In these versions the tag variable is `tags`; newer releases deprecate it in favor of `ec2_tags`.

## 3. Role structure
`ansible/roles/webserver/` follows the `ansible-galaxy init` layout:
- `tasks/main.yml`: installs nginx (with retries), deploys config and page, enables and starts the service, and checks that it answers locally
- `defaults/main.yml`: package, service, and page variables
- `handlers/main.yml`: restarts nginx only when the config changes
- `templates/`: `index.html.j2` and `hardening.conf.j2`

## 4. Idempotency
Run 1 (`evidence/idempotency-run1.txt`) applied the configuration. Run 2 (`evidence/idempotency-run2.txt`) reported `changed=0` for the host. Tasks use declarative modules, the page template contains no timestamps, and the handler fires only on a real config change.

## 5. Pipeline integration and connection method
**Chosen: Option A, Ansible over SSM** (the `community.aws.aws_ssm` connection plugin).

Why:
- The security group opens port 80 only, so there is no inbound SSH at all.
- There is no private key to generate, store, or clean up, so nothing to leak or forget to delete.
- The connection uses the same session-scoped AWS credentials the workflow already uses. They are stored as environment-scoped secrets on `staging` and refreshed per session. No long-lived credentials are stored.
- File transfer uses the existing S3 state bucket.

Option B (an ephemeral key pair) would still require inbound port 22 for the runner, plus generate and delete logic with `if: always()`. A stored long-lived key or port 22 open to `0.0.0.0/0` was ruled out as a security finding.

The workflow (`.github/workflows/assignment2-deploy.yml`, scoped with `paths: assignment2/**`) runs `terraform apply`, waits for the instance to report `Online` in SSM, runs the role, and finishes with an HTTP smoke test. Evidence: `evidence/pipeline-run.png`.

**Issues found and fixed.** Overlapping runs on the PR branch and the merge created several instances at once, and `dnf` failed on two hosts with a missing cache file. I added a `concurrency` group so runs queue instead of overlapping, and `retries`/`until` on the install task. The following run was green.

## 6. Golden AMI
`packer/golden.pkr.hcl` builds from the latest Amazon Linux 2023 AMI with the `amazon-ebs` builder. It installs nginx, writes the same hardening config and a static page, and enables the service, so no configuration is needed at launch. The build took 5 minutes 22 seconds and produced `ami-0a9d32cdab6f3f29e`. Evidence: `evidence/packer-build.txt` and `evidence/golden-ami.png`.

## 7. Boot-time comparison
Time from the start of `terraform apply` to the first HTTP 200, single runs on a `t3.micro`:

| Flow | Time |
|---|---|
| Terraform + Ansible (over SSM) | 81.7 s |
| Golden AMI | 27.7 s |

The Ansible total includes waiting for SSM registration, the package install, and the role run. The golden AMI skips all of that, so it launches about 54 seconds (about 3x) faster. These are single measurements, so treat them as indicative rather than exact. Evidence: `evidence/boot-time-ansible.txt` and `evidence/boot-time-golden.txt`.

## 8. Recommendation
**Dozens of deploys per day: golden AMI.** At that frequency, launch time and reliability matter. A pre-baked image removes the dependency on package mirrors and the Ansible run at launch, which is where my pipeline failed. Every instance is identical and scaling out is fast. The cost is a rebuild-and-publish pipeline for the image and storage for old AMIs and snapshots, but that cost is spread over many deployments.

**Once a month: Terraform + Ansible.** There is no image pipeline to maintain, the extra minute of boot time is irrelevant, and configuration changes take effect by editing the role and rerunning. Patching is also simpler for a team that rarely deploys. The trade-offs are possible drift between runs and exposure to mirror or network failures at launch time.

A hybrid is common: Ansible builds the golden image, so one role serves both approaches.

## 9. Conclusion
Both approaches reach the same end state. Configuration management is flexible and easy to change, and a golden image is faster and more predictable at launch, at the cost of an image pipeline. Using SSM for the connection avoided SSH keys and open ports. The measured difference (81.7 s vs 27.7 s) and the pipeline failure I hit both support using golden images where deployment frequency is high.

## Cleanup
All instances, security groups, the golden AMI, and its snapshot were removed (`evidence/teardown.txt`). One snapshot remains in the account (`snap-0878d1686fd3a1f66`); it belongs to the earlier lab's `myfirstimage` AMI and is not part of this assignment.
