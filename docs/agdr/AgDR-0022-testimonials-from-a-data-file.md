---
id: AgDR-0022
timestamp: 2026-12-06T20:10:00Z
agent: claude
model: claude-opus-5-5
trigger: user-prompt
status: executed
---

# Render testimonials at build time from one data file

> In the context of the first customer testimonial on apexyard.ai, facing the need to add later testimonials without new markup, I decided to keep the testimonials in `data/testimonials.json` and render them into `index.html` at build time, to achieve one-entry additions and a page that works without JavaScript, accepting one more render step in the preview build and the public tree.

## Context

- The owner wants each later testimonial to be one data entry, not new markup (#260).
- The site is static HTML. `shared-chrome.py` already writes shared blocks between markers and checks them with `--check`.
- The section must work without JavaScript and must not publish the data file.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| Hand-written HTML for each testimonial | No new script | Each new entry is new markup; the credit rules are easy to break |
| Client-side fetch of a JSON file | No build step | Needs JavaScript; publishes the data file; content is invisible to crawlers until the script runs |
| **Build-time render from a data file (chosen)** | One entry per testimonial; works without JavaScript; `--check` catches drift; follows the `shared-chrome.py` pattern | One more step in `preview-build.yml` and `public-tree.sh`; `shell-tests.yml` watches one more path |

## Decision

Chosen: **build-time render from `data/testimonials.json`**, because it meets the one-entry rule, keeps the page static, and reuses a pattern the repo already has.

## Consequences

- `render-testimonials.py` writes the block between `<!-- BEGIN testimonials -->` and `<!-- END testimonials -->` and escapes every field.
- `public-tree.sh` and the preview build run the renderer; `data/` is never published.
- `shell-tests.yml` runs `test-testimonials.sh` when the data file changes.
- The credit level in each entry limits which personal fields the page shows. The consent record stays outside the repository.

## Artifacts

- Ticket me2resh/apexyard-site#260
