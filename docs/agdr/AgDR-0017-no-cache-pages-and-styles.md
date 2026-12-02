---
id: AgDR-0017
timestamp: 2026-12-02T19:45:00Z
agent: claude-code
model: claude-opus-5-5
trigger: user-prompt
status: executed
category: ci
---

# Send pages, stylesheets and scripts with Cache-Control no-cache

> In the context of a static site that changes its pages and stylesheets together, facing browsers that paired a new page with an old stylesheet after a deploy, I decided to send the top-level pages, stylesheets and scripts with `Cache-Control: no-cache` on every deploy. This keeps every page and its styles in step, and I accept one conditional request per file on each visit.

## Context

- The deploys sync the site to S3 with no `Cache-Control` header. A browser then guesses how long to keep a file from its `Last-Modified` date.
- On 2 Dec 2026 the owner saw the staging home page with an old `site.css` and the new `index.html`. The star button and the new hero link had no styles. A hard refresh fixed it. The served file was correct.
- The stylesheets and scripts have fixed names (`site.css`, `product.js`). They carry no version in the name.
- The CloudFront invalidation after each deploy clears the CDN cache, but not the browser cache.
- The owner chose a lasting fix on 2 Dec 2026.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| `no-cache` on top-level pages, stylesheets and scripts | Small change in the deploy only. Every visit checks freshness. An unchanged file returns 304 with no body | One conditional request per file per visit |
| A short `max-age`, for example 5 minutes | Fewer requests | A page and its stylesheet can still disagree for up to 5 minutes after a deploy |
| Versioned file names (`site.<hash>.css`) and a long cache | Best caching | A build step to rename files and rewrite every page link. The site has no build step |
| No change, hard-refresh when needed | Nothing to build | Visitors can see a broken page after each deploy |

## Decision

Chosen: **`no-cache` on the top-level pages, stylesheets and scripts**.

- `.github/scripts/publish-no-cache.sh` sends each top-level `*.html`, `*.css` and `*.js` again after the sync. It sets `Cache-Control: no-cache` and the right content type.
- It runs on every deploy, so unchanged files also get the header.
- `deploy-staging-v2.yml` calls it for the staging bucket, and skips `docs.html`, which that sync excludes.
- `deploy-aws.yml` calls it for both buckets. On production it skips the staging-only `previews.html` and `staging-only.js`.
- `install.html` keeps its own upload with a 5-minute cache.
- Images, fonts, markdown alternates and the docs build keep their current upload.

## Consequences

- After a deploy, the next visit loads the new page and the new stylesheet together.
- Each visit makes one conditional request per page, stylesheet and script. An unchanged file returns 304.
- Versioned file names stay an option if traffic grows.

## Artifacts

- Script: `.github/scripts/publish-no-cache.sh`
- Test: `.github/tests/test-publish-no-cache.sh`
- Ticket: me2resh/apexyard-site#228
