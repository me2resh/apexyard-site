#!/usr/bin/env bash
#
# #240: each deploy job assumes its scoped role, and no workflow names the old
# shared deploy role. Static checks on the workflows, and cases for
# .github/scripts/check-deploy-role.sh.
#
#   deploy-aws.yml deploy-production    -> apexyard-site-prod-deployer
#   deploy-aws.yml deploy-staging       -> apexyard-site-preview-deployer
#   deploy-aws-staging.yml deploy       -> apexyard-site-preview-deployer
#   preview-deploy.yml deploy           -> apexyard-site-preview-deployer
#   deploy-staging-v2.yml deploy        -> apexyard-site-staging-deployer (unchanged)

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
wf="$root/.github/workflows"
check="$root/.github/scripts/check-deploy-role.sh"
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }
has() { grep -Eq -- "$2" "$1"; }
lacks() { ! grep -Eq -- "$2" "$1"; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Print one job block: from "  <name>:" to the next two-space job key.
job() { # <workflow> <job>
  awk -v name="  $2:" '
    $0 == name { on = 1; print; next }
    on && /^  [a-z][a-z0-9_-]*:$/ { exit }
    on { print }
  ' "$1"
}

job "$wf/deploy-aws.yml" deploy-production >"$tmp/prod"
job "$wf/deploy-aws.yml" deploy-staging >"$tmp/aws-staging"
job "$wf/deploy-aws.yml" approve-production >"$tmp/approve"
job "$wf/deploy-aws.yml" docs >"$tmp/docs"
job "$wf/deploy-aws-staging.yml" deploy >"$tmp/staging"
job "$wf/preview-deploy.yml" deploy >"$tmp/preview"

prod_var='\$\{\{ vars\.AWS_PROD_DEPLOY_ROLE_ARN \}\}'
preview_var='\$\{\{ vars\.AWS_PREVIEW_DEPLOY_ROLE_ARN \}\}'
prod_check='check-deploy-role\.sh AWS_PROD_DEPLOY_ROLE_ARN apexyard-site-prod-deployer$'
preview_check='check-deploy-role\.sh AWS_PREVIEW_DEPLOY_ROLE_ARN apexyard-site-preview-deployer$'

# The check step comes before the step that assumes the role.
check_first() { # <job-file>
  awk '
    /check-deploy-role\.sh/ && !seen_cfg { checked = 1 }
    /aws-actions\/configure-aws-credentials/ { seen_cfg = 1; if (!checked) bad = 1 }
    END { exit (seen_cfg && !bad) ? 0 : 1 }
  ' "$1"
}
count() { grep -cE -- "$2" "$1"; }

# AC1: production
assert "prod: job reads the production role variable"    has "$tmp/prod" "^      ROLE_ARN: ${prod_var}$"
assert "prod: job checks for apexyard-site-prod-deployer" has "$tmp/prod" "$prod_check"
assert "prod: the check runs before the role is assumed"  check_first "$tmp/prod"
assert "prod: assumes the role from ROLE_ARN"             has "$tmp/prod" 'role-to-assume: \$\{\{ env\.ROLE_ARN \}\}'
assert "prod: assumes one role only"                      test "$(count "$tmp/prod" 'role-to-assume:')" -eq 1
assert "prod: never reads the preview variable"           lacks "$tmp/prod" 'AWS_PREVIEW_DEPLOY_ROLE_ARN'
assert "prod: runs only on main"                          has "$tmp/prod" "^    if: github\.ref == 'refs/heads/main'$"
assert "prod: declares no environment"                    lacks "$tmp/prod" '^    environment:'
assert "approval job assumes no role"                     lacks "$tmp/approve" 'role-to-assume|ROLE_ARN'
assert "docs job assumes no role"                         lacks "$tmp/docs" 'role-to-assume|ROLE_ARN'
assert "deploy-aws.yml has no workflow-level role"        lacks "$wf/deploy-aws.yml" '^  ROLE_ARN:'

# AC2: staging and preview
assert "aws staging: job reads the preview role variable" has "$tmp/aws-staging" "^      ROLE_ARN: ${preview_var}$"
assert "aws staging: job checks for the preview role"     has "$tmp/aws-staging" "$preview_check"
assert "aws staging: check runs before the role"          check_first "$tmp/aws-staging"
assert "aws staging: never reads the production variable" lacks "$tmp/aws-staging" 'AWS_PROD_DEPLOY_ROLE_ARN'
assert "aws staging: runs only on main"                   has "$tmp/aws-staging" "^    if: github\.ref == 'refs/heads/main'$"
for name in staging preview; do
  file="$wf/deploy-aws-staging.yml"
  [ "$name" = preview ] && file="$wf/preview-deploy.yml"
  assert "$name: workflow reads the preview role variable" has "$file" "^  ROLE_ARN: ${preview_var}$"
  assert "$name: job checks for the preview role"          has "$tmp/$name" "$preview_check"
  assert "$name: the check runs before the role"           check_first "$tmp/$name"
  assert "$name: assumes the role from ROLE_ARN"           has "$tmp/$name" 'role-to-assume: \$\{\{ env\.ROLE_ARN \}\}'
  assert "$name: assumes one role only"                    test "$(count "$file" 'role-to-assume:')" -eq 1
  assert "$name: never reads the production variable"     lacks "$file" 'AWS_PROD_DEPLOY_ROLE_ARN'
  assert "$name: declares no environment"                  lacks "$tmp/$name" '^    environment:'
done
assert "staging: runs only on main"                       has "$tmp/staging" "^    if: github\.ref == 'refs/heads/main'$"
assert "staging: manual dispatch only"                    lacks "$wf/deploy-aws-staging.yml" '^  (push|pull_request|workflow_run):'
assert "preview: runs from workflow_run only"             bash -c "grep -E '^  [a-z_]+:' '$wf/preview-deploy.yml' | sed -n '1p' | grep -qx '  workflow_run:'"
assert "the production variable is read in one job only"  test "$(grep -l 'AWS_PROD_DEPLOY_ROLE_ARN' "$wf"/*.yml | wc -l | tr -d ' ')" -eq 1

# deploy-staging-v2.yml keeps its environment-scoped role.
assert "staging v2 keeps the staging-deployer variable"   has "$wf/deploy-staging-v2.yml" 'role-to-assume: \$\{\{ vars\.STAGING_OVERLAY_ROLE_ARN \}\}'

# AC3: no workflow names the shared role, and no workflow has a literal role ARN.
assert "no workflow names github-actions-deployer"        bash -c "! grep -l 'github-actions-deployer' '$wf'/*.yml"
assert "no workflow has a literal role ARN"               bash -c "! grep -lE 'arn:aws:iam::[0-9]+:role/' '$wf'/*.yml"

# AC4: the scoped roles allow ListBucket, PutObject and DeleteObject on their
# bucket, and ListDistributions and CreateInvalidation. They do not allow
# GetObject, so no switched job may read from S3.
aws_calls() { # <job-file> : print each distinct "aws <service> <command>"
  grep -vE '^\s*#' "$1" | grep -oE 'aws (s3|s3api|cloudfront|iam|sts) [a-z-]+' | sort -u
}
script_calls() { grep -vE '^\s*#' "$root/.github/scripts/$1" | grep -oE 'aws (s3|s3api|cloudfront) [a-z-]+' | sort -u; }
allowed_calls() { # <job-file>
  local calls bad_calls
  calls=$(aws_calls "$1")
  grep -q 'publish-no-cache\.sh' "$1" && calls=$(printf '%s\n%s' "$calls" "$(script_calls publish-no-cache.sh)")
  grep -q 'invalidate-cloudfront\.sh' "$1" && calls=$(printf '%s\n%s' "$calls" "$(script_calls invalidate-cloudfront.sh)")
  bad_calls=$(printf '%s\n' "$calls" | sed '/^$/d' | grep -vxE 'aws s3 (sync|cp)|aws cloudfront (list-distributions|create-invalidation)')
  [ -z "$bad_calls" ] || { echo "    not allowed: $bad_calls"; return 1; }
}
no_s3_read() { ! grep -vE '^\s*#' "$1" | grep -qE 'aws s3 (cp|sync) +"?s3://'; }
for name in prod aws-staging staging preview; do
  assert "$name: every AWS call is allowed by its role"   allowed_calls "$tmp/$name"
  assert "$name: no AWS call reads from S3"               no_s3_read "$tmp/$name"
done
assert "prod: writes only the production bucket"          lacks "$tmp/prod" 'BUCKET_STAGING|apexyard-site-staging'
assert "aws staging: writes only the staging bucket"      lacks "$tmp/aws-staging" 'BUCKET_PROD|apexyard-site-prod'
assert "preview: never names the production bucket"       lacks "$wf/preview-deploy.yml" 'apexyard-site-prod'

# check-deploy-role.sh cases
run_check() { # <expect-rc> <role-arn> <variable> <role>
  local want=$1 arn=$2 rc
  shift 2
  ROLE_ARN="$arn" "$check" "$@" >"$tmp/out" 2>&1
  rc=$?
  [ "$rc" -eq "$want" ]
}
prod_arn='arn:aws:iam::340541183783:role/apexyard-site-prod-deployer'
preview_arn='arn:aws:iam::340541183783:role/apexyard-site-preview-deployer'
shared_arn='arn:aws:iam::340541183783:role/github-actions-deployer'
assert "check: production ARN passes"                     run_check 0 "$prod_arn" AWS_PROD_DEPLOY_ROLE_ARN apexyard-site-prod-deployer
assert "check: preview ARN passes"                        run_check 0 "$preview_arn" AWS_PREVIEW_DEPLOY_ROLE_ARN apexyard-site-preview-deployer
assert "check: empty variable fails"                      run_check 1 "" AWS_PROD_DEPLOY_ROLE_ARN apexyard-site-prod-deployer
assert "check: the error names the variable"              grep -q 'AWS_PROD_DEPLOY_ROLE_ARN' "$tmp/out"
assert "check: shared role fails for production"          run_check 1 "$shared_arn" AWS_PROD_DEPLOY_ROLE_ARN apexyard-site-prod-deployer
assert "check: shared role fails for preview"             run_check 1 "$shared_arn" AWS_PREVIEW_DEPLOY_ROLE_ARN apexyard-site-preview-deployer
assert "check: preview role fails for production"         run_check 1 "$preview_arn" AWS_PROD_DEPLOY_ROLE_ARN apexyard-site-prod-deployer
assert "check: production role fails for preview"         run_check 1 "$prod_arn" AWS_PREVIEW_DEPLOY_ROLE_ARN apexyard-site-preview-deployer
assert "check: a suffix on the role name fails"           run_check 1 "${prod_arn}-x" AWS_PROD_DEPLOY_ROLE_ARN apexyard-site-prod-deployer
assert "check: a role path prefix fails"                  run_check 1 "arn:aws:iam::340541183783:role/x/apexyard-site-prod-deployer" AWS_PROD_DEPLOY_ROLE_ARN apexyard-site-prod-deployer
assert "check: an unknown role name fails"                run_check 1 "arn:aws:iam::340541183783:role/other" AWS_PROD_DEPLOY_ROLE_ARN other

echo
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
