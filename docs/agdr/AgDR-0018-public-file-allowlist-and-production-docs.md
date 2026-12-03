---
id: AgDR-0018
timestamp: 2026-12-03T12:00:00Z
agent: claude-code
model: claude-opus-5-5
trigger: user-prompt
status: executed
category: ci
---

# Publish an allowlist of site files, and publish /docs to production

> In the context of deploys that synced the whole checkout with a list of excludes, facing audit findings that repo tooling and raw source files reached the bucket and that production served no /docs, I decided to build each upload folder from an allowlist and to copy the staging docs build into the production deploy. New files then stay off the site until someone adds them to the list, and I accept that a new public folder needs a one-line change.

## Context

- The audits of 2 Dec 2026 found that the production sync published `CLAUDE.md`, `.claude/`, `.githooks/` and the raw `*.md.gen` files (threat model TM-I1, GEO checks G6 and G10b).
- Each of the four syncs had its own list of excludes. A new tooling file reached the bucket unless someone added it to all four lists.
- `aws s3 sync --delete` does not delete a key that an exclude matches. An exclude could not remove the copies that production already serves.
- `apply-features.sh` deleted `AGENTS.md`. Production serves it today, and the GEO check treats it as the entry point for visiting coding agents. The repository is public.
- Only `deploy-staging-v2.yml` built `/docs`. Production returned 404 for `/docs` while nine pages link it (docs audit D1, SEO audit S1, GEO check G1).

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| Allowlist folder built by one script | One list for every deploy. A new file stays off the site by default. `--delete` removes the old keys | A new public folder or file type needs a line in the script |
| Add more excludes to the four syncs | Small change | Four lists to keep in step. Old keys stay in the bucket. The next tooling file leaks again |
| Delete the tooling files in `apply-features.sh` | One place | Still a deny list. Mixes feature filtering with publishing |

For /docs: copy the staging `docs` job and publish step into `deploy-aws.yml`, or remove every `/docs` link from production. The links are the main navigation, so the copy is the only option that keeps the site whole.

## Decision

Chosen: **an allowlist folder, and the docs build in the production deploy**.

- `.github/scripts/public-tree.sh` copies the top-level pages, stylesheets and scripts, a named list of manifests and icons, the asset folders, and `og/*.png`. It writes each `*.md.gen` at its clean `.md` name. It skips hidden entries and symbolic links.
- All four bucket syncs read its output: `deploy-aws.yml` (staging and production), `deploy-staging-v2.yml`, `deploy-aws-staging.yml` and `preview-deploy.yml`.
- `apply-features.sh` keeps `AGENTS.md`.
- `deploy-aws.yml` has a `docs` job with no AWS access, built with `SITE_FEATURES_PRODUCTION`. `approve-production` waits for it. `deploy-production` publishes `/docs` with the staging cache headers, then fails when `/docs` or `/docs/quickstart/start-here` does not return 200.
- The production approval job, its environment gate and the role ARN do not change.

## Consequences

- The first production deploy after this change deletes `/CLAUDE.md`, `/.claude/*`, `/.githooks/*` and `/*.md.gen` from the bucket. `/AGENTS.md` stays.
- `.github/tests/test-public-tree.sh` fails when the folder holds a tooling path, misses a public file, or misses an asset that a page names.
- A new public folder or file type must be added to `public-tree.sh`. The asset check in the test catches a page that names a missing file.

## Artifacts

- Script: `.github/scripts/public-tree.sh`
- Tests: `.github/tests/test-public-tree.sh`, `.github/tests/test-docs-deploy.sh`
- Ticket: me2resh/apexyard-site#236
