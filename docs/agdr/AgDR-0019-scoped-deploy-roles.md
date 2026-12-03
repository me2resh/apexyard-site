---
id: AgDR-0019
timestamp: 2026-12-03T12:00:00Z
agent: claude-code
model: claude-opus-5-5
trigger: user-prompt
status: executed
category: ci
---

# Deploy the site with two scoped roles, named in repository variables

> In the context of site workflows that deploy production and previews with one broad shared AWS role, facing threat-model findings TM-T1, TM-E1 and TM-T3, I decided to move the production job to `apexyard-site-prod-deployer` and the staging and preview jobs to `apexyard-site-preview-deployer`. Repository variables hold the ARNs, and a check step stops a job when its variable names a different role. This keeps preview content out of production, and I accept that the owner must set two variables before the next main deploy.

## Context

- The site threat model of 2 Dec 2026 found that one shared role deploys production and previews (TM-T1, TM-E1, TM-T3).
- A preview can hold pull request content. With the shared role, the preview job could write the production bucket.
- The infrastructure repo now defines two scoped roles in AWS account 340541183783:
  - `apexyard-site-prod-deployer` trusts only `deploy-aws.yml` on `main`. It can list, put and delete objects in `apexyard-site-prod`, list distributions, and invalidate the production distribution.
  - `apexyard-site-preview-deployer` trusts only `preview-deploy.yml`, `deploy-aws-staging.yml` and `deploy-aws.yml` on `main`. It can do the same actions on `apexyard-site-staging` and the staging distribution only.
- Each trust policy checks the OIDC `sub` claim (`ref:refs/heads/main`) and the `job_workflow_ref` claim (the workflow file on `main`).
- Neither scoped role allows `s3:GetObject`. Both deny object-version deletes and CloudTrail changes.
- `deploy-staging-v2.yml` declares `environment: staging`. It uses the environment-scoped `apexyard-site-staging-deployer` through the `STAGING_OVERLAY_ROLE_ARN` variable. That role is not in the preview role trust, and it is not the shared role.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| Repository variables plus a check step that names the expected role | Follows the existing `STAGING_OVERLAY_ROLE_ARN` pattern. The workflow states the role name. A wrong or empty variable fails before any AWS call | The owner must set two variables before the next main deploy |
| Literal ARNs in each workflow, as today | No owner step | An account or role change needs a workflow edit. Differs from the newer variable pattern |
| Repository secrets | Value hidden in logs | An ARN is not a secret. Hidden values are harder to review |

## Decision

Chosen: **repository variables plus a check step that names the expected role**.

- `AWS_PROD_DEPLOY_ROLE_ARN` holds the production role ARN. Only the `deploy-production` job of `deploy-aws.yml` reads it.
- `AWS_PREVIEW_DEPLOY_ROLE_ARN` holds the preview role ARN. The `deploy-staging` job of `deploy-aws.yml`, `deploy-aws-staging.yml` and `preview-deploy.yml` read it.
- `.github/scripts/check-deploy-role.sh` runs before `configure-aws-credentials`. It fails when the variable is empty or names a role other than the expected one.
- `deploy-production` also checks `github.ref == 'refs/heads/main'`. The job already depended on the main-only staging job. The direct check states the trust condition in the job.
- `deploy-staging-v2.yml` keeps its environment-scoped role.

## Consequences

- A preview or staging job cannot write the production bucket or invalidate the production distribution.
- The shared role is no longer named in any site workflow. The infrastructure repo can remove the site from the shared role after one good production deploy and one good preview deploy.
- If the owner does not set the two variables, the deploy jobs fail at the check step. No AWS call runs.
- The production change is proven only after it reaches `main`.

## Artifacts

- Script: `.github/scripts/check-deploy-role.sh`
- Test: `.github/tests/test-deploy-roles.sh`
- Workflows: `deploy-aws.yml`, `deploy-aws-staging.yml`, `preview-deploy.yml`
- Ticket: me2resh/apexyard-site#240
