---
id: AgDR-0023
timestamp: 2026-12-11T22:00:00Z
agent: claude
model: claude-opus-5-5
trigger: user-prompt
status: executed
---

# Check the apexscript.com footer link in CI

> When apexscript.com went public, the temporary link-check exclude for it was no longer needed. I decided to remove the exclude, so that CI checks the footer link again. The cost is that the link check now fails if apexscript.com goes down.

## Context

- The shared footer links to https://apexscript.com (#268).
- Before the public launch, apexscript.com returned HTTP 401, so #269 excluded it from `link-check.yml` and added a comment to remove the exclude when the site is public.
- On 11 December 2026, https://apexscript.com/ returns 200 without a login.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| Keep the exclude | The link check does not depend on another site | A broken footer link on every page goes unnoticed |
| **Remove the exclude (chosen)** | CI checks the footer link like every other external link. The temporary exclude no longer exists. | A link-check run fails while apexscript.com is down |

## Decision

Chosen: **remove the exclude**. The exclude was temporary by design. The footer link is on every page, so CI must check it.

## Consequences

- `link-check.yml` has no apexscript.com exclude and no #268 comment.
- An apexscript.com outage makes the link check fail. The response is to fix apexscript.com, not to add the exclude again.

## Artifacts

- Ticket me2resh/apexyard-site#296
- Earlier exclude: me2resh/apexyard-site#269 (ticket #268)
