# Search keywords

This is the first keyword list for apexyard.ai (#238). It has no search-volume data. It comes from the words that buyers use for this kind of tool.

Revise this list from Search Console data after the production release. Search Console shows the queries that bring visitors to the site. Keep the terms that bring visitors. Remove the terms that bring none after three months.

## Voice rule

- Headings keep the plain words: process, rules, checkpoint.
- The search terms go in page titles, meta descriptions, the home page questions and the docs pages.
- Name no outside company or product other than the coding agents that ApexYard supports.

## Engineering leaders

- governance
- guardrails
- audit trail
- human approval
- AI coding policy
- agentic SDLC

## Developers

- Claude Code hooks
- code review before merge
- Codex
- Cursor
- OpenCode
- Pi
- omp

Add `agy` to the developer list in the framework release that supports it. The check below does not read this line.

## Pages

`.github/tests/test-keywords.sh` checks each page in this table. The page title or the meta description must hold at least one term from the list of its audience. The match ignores letter case and needs whole words.

| Page | Audience |
| --- | --- |
| `index.html` | Engineering leaders |
| `agentic-sdlc.html` | Engineering leaders |
| `docs:quickstart/governance-for-ai-coding-agents` | Engineering leaders |
| `docs:roles-and-agents/claude-code-hooks` | Developers |

A `docs:` page is a page in `docs-site/content-map.mjs`. The check reads its `title` and `description`.
