#!/usr/bin/env bash
#
# Stop a deploy job before any AWS call when its role ARN is wrong (#240).
#
# Each deploy job reads its role ARN from a repository variable. This script
# checks that the value names the scoped role that the job must assume:
#
#   - the production job:              apexyard-site-prod-deployer
#   - the staging and preview jobs:    apexyard-site-preview-deployer
#
# An empty variable, a different role, or the old shared deploy role fails
# the job with an error that names the variable. The check runs before the
# configure-aws-credentials step, so a wrong value never reaches AWS.
#
# Usage: ROLE_ARN=<value> check-deploy-role.sh <variable-name> <role-name>

set -euo pipefail

var=${1:?check-deploy-role: missing <variable-name>}
role=${2:?check-deploy-role: missing <role-name>}
arn=${ROLE_ARN:-}

case "$role" in
  apexyard-site-prod-deployer | apexyard-site-preview-deployer) ;;
  *)
    echo "::error::check-deploy-role: ${role} is not a scoped site deploy role." >&2
    exit 1
    ;;
esac

if [ -z "$arn" ]; then
  echo "::error::Set the ${var} repository variable to the ARN of ${role}. See AgDR-0019." >&2
  exit 1
fi

if ! [[ "$arn" =~ ^arn:aws:iam::[0-9]{12}:role/${role}$ ]]; then
  echo "::error::The ${var} repository variable must name the role ${role}. It names a different role. See AgDR-0019." >&2
  exit 1
fi

echo "check-deploy-role: ${var} names ${role}"
