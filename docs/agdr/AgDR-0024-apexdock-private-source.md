---
id: AgDR-0024
timestamp: 2026-12-12T07:17:45Z
agent: claude
model: claude-opus-5-5
trigger: user-prompt
status: executed
---

# ApexDock files come from a private source, and the site deploy leaves them alone

> In the context of the gated `/apexdock/` page and its DMG, which are tracked in this public repo, facing an edge password that hides nothing (threat model AY-4), I decided to exclude `apexdock/*` from the production sync and to have the owner upload the files from a private source, to make the gate real, accepting a manual upload step for each new ApexDock release.

## Context

- `apexdock/index.html`, the onboarding page, five guide images and `ApexDock-0.8.0.dmg` are tracked on `main` of this public repo. Anyone can download the DMG from GitHub, so the CloudFront Function password gives no confidentiality.
- The production deploy runs `aws s3 sync ... --delete` from the published tree. If the files leave the repo without an exclude, the next deploy deletes them from the bucket.
- The owner wants no new bucket, role or secret for this. The owner sets every secret.
- The owner approved the plan on 12 Dec 2026. Ticket: #299.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| A. Exclude `apexdock/*` from the production sync. The owner uploads the files once per release from the private repo or machine | No new bucket, role or secret. Small change. The gate and the bucket stay as they are | A manual upload for each new ApexDock release |
| B. A new private bucket and a second CloudFront origin for `/apexdock/*` | Clean split between public and private content | New bucket, origin and policy. More infra for a few files |
| C. A CI role trusted by the private repo, which uploads on release | No manual step | A new role and trust policy, which the owner must create. Larger risk surface |
| D. Keep the files in the public repo | No change | The gate stays a facade (AY-4) |

## Decision

Chosen: **A**, because it makes the gate real with the smallest change and no new credential, and ApexDock releases are rare.

- The `apexdock/` folder leaves the published tree, so staging no longer serves ApexDock.
- A shell test fails if any production sync with `--delete` lacks the exclude.
- The files leave the repo in a later step, only after the private upload serves them. Git history keeps the old DMG; a history rewrite is a separate decision.
- Treat `ApexDock-0.8.0.dmg` and the current gated pages as already public: they stay readable in the public git history. The gate protects only files that never enter this repo, starting with the next ApexDock release.
- The SHA-256 checksum of the DMG goes on the gated page in the upload step (#299), not in this change.

## Consequences

- The production deploy never uploads or deletes `apexdock/*` objects.
- Each ApexDock release needs a manual upload, with the owner's own AWS credentials, plus a cache invalidation.
- Option C stays open if releases become frequent.

## Artifacts

- Ticket: #299
- Plan: owner's private portfolio repo, `projects/apexyard-site/audits/2026-12-12/dns-mail-apexdock-plan.md`, section 4
