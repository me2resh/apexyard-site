---
owner: "me2resh"
verified_by: "me2resh"
verified_on: 2026-12-10
stale_after: 2027-01-09
sources:
  - "docs/agdr/AgDR-0001-pr-staging-previews.md"
  - "docs/agdr/AgDR-0002-split-preview-build-and-deploy.md"
  - "docs/agdr/AgDR-0004-staging-private-overlay.md"
  - "docs/agdr/AgDR-0005-product-home-and-docs-page.md"
  - "docs/agdr/AgDR-0006-docs-sub-build.md"
  - "docs/agdr/AgDR-0006-private-terms-check.md"
  - "docs/agdr/AgDR-0007-private-terms-in-pr-text.md"
  - "docs/agdr/AgDR-0008-docs-ste100-lint.md"
  - "docs/agdr/AgDR-0009-install-path.md"
  - "docs/agdr/AgDR-0010-shell-tests-paths.md"
  - "docs/agdr/AgDR-0011-staging-only-files-and-deploy-stats.md"
  - "docs/agdr/AgDR-0012-architecture-page-in-docs.md"
  - "docs/agdr/AgDR-0013-docs-markdown-processor.md"
  - "docs/agdr/AgDR-0014-proof-figure-evidence.md"
  - "docs/agdr/AgDR-0014-sha-pin-actions.md"
  - "docs/agdr/AgDR-0015-deploy-time-feature-flags.md"
  - "docs/agdr/AgDR-0016-docs-build-feature-flags.md"
  - "docs/agdr/AgDR-0017-no-cache-pages-and-styles.md"
  - "docs/agdr/AgDR-0018-public-file-allowlist-and-production-docs.md"
  - "docs/agdr/AgDR-0019-scoped-deploy-roles.md"
  - "docs/agdr/AgDR-0020-shared-menu-and-footer.md"
  - "docs/agdr/AgDR-0021-live-hotfix-through-main.md"
  - "docs/agdr/AgDR-0022-testimonials-from-a-data-file.md"
version: 1
status: active
---

<!-- Written by /harness-map. Run /harness-map refresh to update this file. -->

# Decision rules

- AgDR-0001: Pull-request previews use the shared staging environment (rule-id: docs/agdr/AgDR-0001-pr-staging-previews)
- AgDR-0002: Split the PR preview into an unprivileged build and a trusted deploy (rule-id: docs/agdr/AgDR-0002-split-preview-build-and-deploy)
- AgDR-0004: Fill staging placeholders from a private overlay in one isolated job (rule-id: docs/agdr/AgDR-0004-staging-private-overlay)
- AgDR-0005: Product home page for buyers, developer material under /docs (rule-id: docs/agdr/AgDR-0005-product-home-and-docs-page)
- AgDR-0006: Generate /docs with Astro Starlight from a pinned framework tag (rule-id: docs/agdr/AgDR-0006-docs-sub-build)
- AgDR-0006: Check tracked files for private terms read from a secret (rule-id: docs/agdr/AgDR-0006-private-terms-check)
- AgDR-0007: Check PR text and commit messages for private terms (rule-id: docs/agdr/AgDR-0007-private-terms-in-pr-text)
- AgDR-0008: Lint the docs for ASD-STE100 in CI (rule-id: docs/agdr/AgDR-0008-docs-ste100-lint)
- AgDR-0009: Serve the install script as plain text at /install (rule-id: docs/agdr/AgDR-0009-install-path)
- AgDR-0010: Run shell tests for waitlist script and style changes (rule-id: docs/agdr/AgDR-0010-shell-tests-paths)
- AgDR-0011: Staging-only files and deploy-time GitHub stats (rule-id: docs/agdr/AgDR-0011-staging-only-files-and-deploy-stats)
- AgDR-0012: Architecture page moves into /docs (rule-id: docs/agdr/AgDR-0012-architecture-page-in-docs)
- AgDR-0013: Docs keep the unified Markdown processor after the astro 7 upgrade (rule-id: docs/agdr/AgDR-0013-docs-markdown-processor)
- AgDR-0014: Keep the proof figure evidence in a checked-in file (rule-id: docs/agdr/AgDR-0014-proof-figure-evidence)
- AgDR-0014: Pin GitHub Actions to commit SHAs (rule-id: docs/agdr/AgDR-0014-sha-pin-actions)
- Deploy-time feature flags for product areas (rule-id: docs/agdr/AgDR-0015-deploy-time-feature-flags)
- Feature flags in the docs build (rule-id: docs/agdr/AgDR-0016-docs-build-feature-flags)
- Send pages, stylesheets and scripts with Cache-Control no-cache (rule-id: docs/agdr/AgDR-0017-no-cache-pages-and-styles)
- Publish an allowlist of site files, and publish /docs to production (rule-id: docs/agdr/AgDR-0018-public-file-allowlist-and-production-docs)
- Deploy the site with two scoped roles, named in repository variables (rule-id: docs/agdr/AgDR-0019-scoped-deploy-roles)
- One shared menu and footer, written from partials and checked in CI (rule-id: docs/agdr/AgDR-0020-shared-menu-and-footer)
- AgDR-0021: Ship the live-site hotfix through main, reverted to the live build (rule-id: docs/agdr/AgDR-0021-live-hotfix-through-main)
- Render testimonials at build time from one data file (rule-id: docs/agdr/AgDR-0022-testimonials-from-a-data-file)

## Last verified

Last verified: 2026-12-10 at 4ec8f7f2.
