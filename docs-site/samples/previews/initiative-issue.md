## User Story
As an operator working on the token-auth initiative, I want the token endpoint so that clients get a signed access token.

## Ship plan
API route: add `POST /auth/token` behind a feature flag.

## Acceptance Criteria
- [ ] A client with a valid key gets a signed token that expires in 15 minutes.
- [ ] Confidence verified: Medium

## Context

The endpoint uses the new key table from milestone 1. The API team builds it. The output is the route, its tests and a short how-to page.

**Value**: High
**Risk**: Medium
**Kill criterion**: the identity provider adds a token API that we can use.

_Source: /plan-initiative on 2026-12-16: see `projects/sample-shop/initiatives/token-auth.md` in the ops fork for the full initiative and the dependency graph._
