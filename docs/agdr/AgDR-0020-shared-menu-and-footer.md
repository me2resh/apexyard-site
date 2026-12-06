---
id: AgDR-0020
timestamp: 2026-12-06T03:40:00Z
agent: claude
model: claude-opus-5-5
trigger: user-prompt
status: executed
---

# One shared menu and footer, written from partials and checked in CI

> In the context of a static site with hand-copied menus and footers on every page, facing seven footer versions and four menu versions, I decided to keep one header partial and one footer partial, write them into each page between marker comments with a small script, and fail CI and deploys on drift. This keeps the pages plain HTML with no runtime include. The cost is one more check step in the workflows.

## Context

- The site is hand-authored static HTML, served from S3 through CloudFront, with no templating step.
- Staging showed seven footers and four menus, so links and labels drifted per page (ticket #256).
- The owner decided one menu and one footer for every page on 6 Dec 2026.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| A. Partials written into each page by a script, with a `--check` mode in CI and deploy workflows | Pages stay plain HTML; no runtime include; drift fails before deploy | Each page still holds a copy; the script must run after a partial change |
| B. Client-side include (JavaScript fetches the menu and footer) | One copy at runtime | Menu and footer missing without JavaScript; layout shift; worse for crawlers and agents |
| C. Adopt a static site generator | Real templates | A rewrite of every page; out of scope for a layout fix |

## Decision

Chosen: **Option A**, because it removes drift without changing how pages are served, keeps the menu and footer in the HTML for crawlers and agents, and adds only a check step to existing workflows.

## Consequences

- `.github/chrome/header.partial` and `footer.partial` are the one source. `.github/scripts/shared-chrome.py` writes them; its `--check` mode runs in the shell-tests, preview, staging and production deploy workflows.
- `.github/chrome/exemptions.json` lists pages that keep their own layout, each with a reason.
- A partial change needs one script run before commit; the check fails otherwise.

## Artifacts

- Ticket: #256
