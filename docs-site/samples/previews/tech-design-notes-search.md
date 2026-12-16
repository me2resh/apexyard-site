# Technical Approach: Add full-text search to notes

Ticket: example-org/notes-app#41
Tier: Heavy
Change types: new data store, API change
Author: Tech Lead
Date: 2026-12-16

## Context

Users must find a note by a word in its body. The list endpoint filters by title only. Acceptance criteria: a search returns matching notes in less than 300 ms at p95, and a deleted note never shows. Not checked: the mobile client.

## Current state

Base revision: `a1b2c3d`. The notes service reads and writes the notes table. The search API filters titles with a SQL `LIKE` query.

## Future state

The search API queries a new search index. A worker updates the index when a note changes.

```mermaid
flowchart LR
    api["Search API (changed)"] -. "not verified" .-> index[("Search index (new)")]
    classDef new stroke-dasharray: 4 2
    class index new
```

## Delta

| Component | Today | After | Why |
|---|---|---|---|
| Search API | Title filter in SQL | Query to the search index | Full-text match on the note body |
| Search index | None | New store, updated by a worker | Fast word lookup |

## Vision fit

Moves toward the vision principle "each service owns its data". The index belongs to the notes service.

## Key decisions

- Use the managed search option of the current database first. See AgDR-0012.

## NFRs and risks

- Performance: p95 search time below 300 ms with 100 000 notes.
- Privacy: the index holds note text. It uses the same access rules as the notes table.
- Risk: the index can lag behind the table. Mitigation: show the update time in the admin view.

## Delivery slices

1. Add the index and the worker behind a feature flag.
2. Change the search API to use the index.
3. Remove the old title filter.

## Verification

- AC1: a load test with 100 000 notes gives p95 below 300 ms.
- AC2: a test deletes a note, then searches for it, and gets no result.

## Open questions

- Is a 5 second index lag acceptable? Owner: product manager.
