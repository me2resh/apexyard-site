# Block the requests to Google, then reload, when a visitor declines a loaded tag

> In the context of a Decline on a page that already loaded the Google tag, facing events that the tag holds and sends later, I decided to block Google hosts in the send functions of the browser, add a page policy and reload, to send nothing after Decline, accepting a page reload and the loss of typed text on that page.

## Context

- The Google tag holds events in a queue. It sends them up to 5 seconds later.
- The `ga-disable-<ID>` flag does not empty that queue.
- The tag also sends the queue when the page closes. A reload alone does not stop it.
- Firefox does not apply a policy from a meta tag to a `fetch` with `keepalive`. A security review of another page measured this.
- The site policy at the CDN holds fixed script hashes. The infrastructure repository owns that list.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| Set `ga-disable` only (before this change) | No reload | Queued events still go out |
| Reload only | Small | The queue goes out when the page closes |
| Add a meta policy, then reload | Small | Firefox still sends a `fetch` with `keepalive` |
| Block the send functions and add a meta policy, then reload | No request left the page in the measured browsers | One reload. The code replaces browser functions |
| Change the CDN policy | One place | A static header cannot follow the choice of a visitor |

## Decision

Chosen: **block the send functions, add a meta policy, then reload**, because it sent nothing after Decline in the three measured engines.

The code blocks Google hosts in `fetch`, `sendBeacon`, `XMLHttpRequest` and the image `src` property. All other requests pass through unchanged. The meta policy is a second layer.

## Consequences

- The two external scripts hold the rule. No inline script changes, so no hash changes.
- A page reloads only when its tag started. The new page adds no tag, so there is no loop.
- A Decline in another tab also reloads a page that has the tag.

## Artifacts

- `product.js`, `docs-consent.js`, `.github/tests/test-docs-analytics.sh`
- Ticket: `me2resh/apexyard-site#341`
