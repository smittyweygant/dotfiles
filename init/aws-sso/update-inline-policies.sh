#!/usr/bin/env bash
# Pushes ClaudeDev-inline-policy.json and ClaudeElevated-inline-policy.json to
# the existing permission sets, then re-provisions them so the account's roles
# pick up the change. Safe to re-run.
#
# Run from this directory, signed in as an administrator:
#   AWS_PROFILE=admin ./update-inline-policies.sh
# Values come from ~/.config/aws-sso/env (see aws-sso-setup).
set -euo pipefail

. "$HOME/.config/aws-sso/env"
I=$AWS_SSO_INSTANCE_ARN
A="aws --no-cli-pager"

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
  # A permission set with no assignment has nothing to provision; the policy
  # applies when it is next assigned.
  $A sso-admin provision-permission-set --instance-arn "$I" --permission-set-arn "$arn" \
    --target-type ALL_PROVISIONED_ACCOUNTS --query 'PermissionSetProvisioningStatus.Status' --output text \
    || echo "$name: nothing provisioned (unassigned)"
  echo "updated $name"
done
