---
id: AgDR-0022
timestamp: 2026-12-06T20:10:00Z
agent: claude
model: claude-opus-5-5
trigger: user-prompt
status: executed
---

# Render testimonials at build time from one data file

> In the context of the first customer testimonial on apexyard.ai, facing the need to add later testimonials without new markup, I decided to keep the testimonials in `data/testimonials.json` and render them into the committed `index.html` with a script, to achieve one-entry additions and a page that works without JavaScript, accepting one render step when the data changes and a `--check` in CI.

## Context

- The owner wants each later testimonial to be one data entry, not new markup (#260).
- The site is static HTML. `shared-chrome.py` already writes shared blocks between markers and checks them with `--check`.
- The section must work without JavaScript and must not publish the data file.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| Hand-written HTML for each testimonial | No new script | Each new entry is new markup; the credit rules are easy to break |
| Client-side fetch of a JSON file | No build step | Needs JavaScript; publishes the data file; content is invisible to crawlers until the script runs |
| **Render from a data file into the committed page (chosen)** | One entry per testimonial; works without JavaScript; `--check` catches drift; follows the `shared-chrome.py` pattern | The author runs the renderer when the data changes; `shell-tests.yml` watches one more path |

## Decision

Chosen: **build-time render from `data/testimonials.json`**, because it meets the one-entry rule, keeps the page static, and reuses a pattern the repo already has.

## Consequences

- `render-testimonials.py` writes the block between `<!-- BEGIN testimonials -->` and `<!-- END testimonials -->` and escapes every field.
- The deploy does not run the renderer. It publishes the committed page, so `apply-features.sh` sets the section sides after the render. A render at deploy time would reset them (review of #263).
- `public-tree.sh` never copies `data/`, and the preview build excludes it.
- `shell-tests.yml` runs `test-testimonials.sh` when the data file changes.
- The credit level in each entry limits which personal fields the page shows. The consent record stays outside the repository.

## Artifacts

- Ticket me2resh/apexyard-site#260
