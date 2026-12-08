# AgDR-0021: Ship the live-site hotfix through main, reverted to the live build

- **Status:** Proposed
- **Date:** 2026-12-06
- **Decision owners:** ApexYard maintainers (owner approval required)
- **Related:** GH-258, staging AgDR-0018 (public file allowlist), AgDR-0023 and AgDR-0043 in the infrastructure repository

> In the context of a live site that runs `f4985114` and fails the Compliance and Monitoring checks, facing a deploy role that only `deploy-aws.yml` on `main` can assume and a `main` that holds 3 undeployed content commits, I decided to revert those commits on the hotfix branch and ship the fixes through the normal `main` deploy, to keep the production approval gate, accepting that the reverted work returns only with the next staging release.

## Context

- Production serves `f4985114` (22 Oct 2026). The `main` head `ca55bcf2` never reached production. Its `approve production` job timed out on 5 Dec 2026.
- `main` holds 4 commits after `f4985114`. Three change site content: #96 (theme toggle), #100 (install content behind a flag) and #103 (home contact line). One, `a2153a6f` (#102), changes CI only.
- The owner decided on 6 Dec 2026 to hotfix the live site only. The full staging release waits for the next ApexYard release.
- The AWS deploy roles trust only the `refs/heads/main` subject. The scoped production role also requires `job_workflow_ref` = `deploy-aws.yml@refs/heads/main` (AgDR-0043 in the infrastructure repository). A run on any other branch cannot write to the production bucket.
- In `deploy-aws.yml`, `deploy-staging` runs only on `refs/heads/main`. `approve-production` needs it. A `workflow_dispatch` from another branch therefore skips the approval and the deploy.
- The repository variable `SITE_V2_ON_STAGING` is `true`. The check from `a2153a6f` stops a `main` push from overwriting the staging bucket.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| **A. Hotfix branch from `main`, revert the 3 content commits, add the fixes, merge to `main`** (chosen) | Uses the existing workflow, role and `production` approval. Production gets exactly `f4985114` plus the fixes. No infrastructure change. | The reverted work leaves `main` until the staging release. The staging release must resolve conflicts in the pages that the hotfix changes. |
| B. Hotfix branch from `f4985114`, deployed from that branch | No revert on `main` | Not possible. The role trust and the workflow `if:` refuse every ref except `main`. |
| C. Add a `ref` input to `deploy-aws.yml` on `main` | `main` keeps its commits | Widens what the production role can ship to any ref. Merging the workflow change also starts a production run of the undeployed `main` content, which the owner must reject. |
| D. Deploy `main` as it is, plus the fixes | Smallest diff | Ships the 3 undeployed commits. The owner decided against this. |
| E. Upload the files by hand | Fast | Bypasses review, the approval gate and the audit trail. |

## Decision

Option A. Keep `a2153a6f`, because its check protects the staging bucket. Port these fixes from `staging` to the hotfix branch:

- the consent-first Google tag loader and banner logic (#154);
- the approved privacy notice text, without the parts for features that the live build does not have;
- the self-hosted fonts, so that no request goes to Google before consent;
- `public-tree.sh` (#236, staging AgDR-0018) for both deploy jobs.

## Consequences

- The owner approves the pull request and then the `approve production` job. The gate does not change.
- The `--delete` sync from the public tree removes `CLAUDE.md`, `netlify.toml`, `_headers`, `_redirects`, `docs/` and the `*.md.gen` keys from the production bucket.
- The next staging release to `main` conflicts in the 6 live pages, `sitemap.xml`, `deploy-aws.yml` and `link-check.yml`. Take the `staging` side for each of them. `staging` already has every fix in this record, and `docs/runbook.md` lands on `staging` in its own pull request.
- The reverted commits #96, #100 and #103 have newer forms on `staging`. They return with the staging release.

## Artifacts

- Issue me2resh/apexyard-site#258.
- `.github/workflows/deploy-aws.yml`, `.github/scripts/public-tree.sh`, `privacy.html`, `docs/runbook.md`.
