#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../terraform"
for ws in ansible golden default; do
  terraform workspace select "$ws" 2>/dev/null || continue
  terraform destroy -auto-approve -var flow="$ws" || true
done

for ami in $(aws ec2 describe-images --owners self \
  --filters "Name=name,Values=assignment2-golden-*" --query 'Images[].ImageId' --output text); do
  snaps=$(aws ec2 describe-images --image-ids $ami \
    --query 'Images[0].BlockDeviceMappings[].Ebs.SnapshotId' --output text)
  aws ec2 deregister-image --image-id $ami
  for s in $snaps; do aws ec2 delete-snapshot --snapshot-id $s; done
done

aws ec2 describe-instances --filters Name=tag:Project,Values=assignment2 \
  Name=instance-state-name,Values=pending,running,stopped \
  --query 'Reservations[].Instances[].InstanceId'
aws ec2 describe-images --owners self --query 'Images[].ImageId'
aws ec2 describe-snapshots --owner-ids self --query 'Snapshots[].SnapshotId'
