#!/usr/bin/env bash
# usage: measure.sh ansible
#        measure.sh golden ami-xxxxxxxx
set -euo pipefail
label=$1; ami=${2:-}
cd "$(dirname "$0")/../terraform"
terraform workspace select -or-create "$label" >/dev/null
start=$(date +%s.%N)

if [ "$label" = "golden" ]; then
  terraform apply -auto-approve -var flow=golden -var ami_id="$ami" >/dev/null
else
  terraform apply -auto-approve -var flow=ansible >/dev/null
fi
ip=$(terraform output -raw public_ip); id=$(terraform output -raw instance_id)

if [ "$label" = "ansible" ]; then
  until [ "$(aws ssm describe-instance-information --filters Key=InstanceIds,Values=$id \
    --query 'InstanceInformationList[0].PingStatus' --output text)" = "Online" ]; do sleep 2; done
  (cd ../ansible && ansible-playbook site.yml >/dev/null)
fi

until curl -fs -m 2 "http://$ip" >/dev/null; do sleep 1; done
end=$(date +%s.%N)
printf "%s: %.1f seconds from terraform apply start to HTTP 200\n" "$label" "$(echo "$end - $start" | bc)" \
  | tee "../evidence/boot-time-$label.txt"
