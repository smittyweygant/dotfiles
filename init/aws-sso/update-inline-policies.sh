#!/usr/bin/env bash
# Pushes ClaudeDev-inline-policy.json and ClaudeElevated-inline-policy.json to
# the existing permission sets, then re-provisions them so the account's roles
# pick up the change. Safe to re-run.
#
# Run signed in as an administrator, from any directory:
#   AWS_PROFILE=admin ./update-inline-policies.sh
# Values come from ~/.config/aws-sso/env (see aws-sso-setup).
set -euo pipefail
cd "$(dirname "$0")"

. "$HOME/.config/aws-sso/env"
I=$AWS_SSO_INSTANCE_ARN
A="aws --no-cli-pager"
err=$(mktemp)
trap 'rm -f "$err"' EXIT

ps_arn() {  # name -> ARN
  for arn in $($A sso-admin list-permission-sets --instance-arn "$I" --query 'PermissionSets[]' --output text); do
    if [ "$($A sso-admin describe-permission-set --instance-arn "$I" --permission-set-arn "$arn" \
          --query PermissionSet.Name --output text)" = "$1" ]; then
      echo "$arn"; return
    fi
  done
  echo "permission set $1 not found" >&2; exit 1
}

for name in ClaudeDev ClaudeElevated; do
  arn=$(ps_arn "$name")
  $A sso-admin put-inline-policy-to-permission-set --instance-arn "$I" \
    --permission-set-arn "$arn" --inline-policy "file://$name-inline-policy.json"
  # A permission set with no account has nothing to provision; the policy
  # applies when it is next assigned.
  accounts=$($A sso-admin list-accounts-for-provisioned-permission-set --instance-arn "$I" \
    --permission-set-arn "$arn" --query 'length(AccountIds || `[]`)' --output text)
  if [ "$accounts" = 0 ]; then
    echo "updated $name (not provisioned to any account; applies at next assignment)"
    continue
  fi
  # A grant or revoke from the elevation service can hold the permission set
  # briefly (ConflictException); retry for up to a minute.
  for try in $(seq 30); do
    if req=$($A sso-admin provision-permission-set --instance-arn "$I" --permission-set-arn "$arn" \
        --target-type ALL_PROVISIONED_ACCOUNTS --query 'PermissionSetProvisioningStatus.RequestId' \
        --output text 2>"$err"); then
      break
    fi
    grep -q ConflictException "$err" && [ "$try" -lt 30 ] || { cat "$err" >&2; exit 1; }
    sleep 2
  done
  # Provisioning is asynchronous; the change is live only once it succeeds.
  status=IN_PROGRESS reason="still in progress after 5 minutes"
  for _ in $(seq 150); do
    out=$($A sso-admin describe-permission-set-provisioning-status --instance-arn "$I" \
      --provision-permission-set-request-id "$req" \
      --query 'PermissionSetProvisioningStatus.[Status,FailureReason]' --output text) || { sleep 2; continue; }
    read -r status reason <<<"$out"
    [ "$status" = IN_PROGRESS ] || break
    sleep 2
  done
  [ "$status" = SUCCEEDED ] || { echo "$name: provisioning $status: $reason" >&2; exit 1; }
  echo "updated $name (provisioned)"
done
