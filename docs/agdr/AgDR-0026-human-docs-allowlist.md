---
id: AgDR-0026
timestamp: 2026-12-16T18:00:00Z
agent: claude
model: claude-opus-5-5
trigger: user-prompt
status: executed
---

# Skill and role pages keep an allowlist of human sections

> The skill and role pages copied each source file word for word, so readers saw the agent's working instructions. I decided that the sync keeps only the sections that a list in the site repo names. Any other section, including a new one in a later release, does not show. A check fails the build when agent text comes back. The cost is that a useful new section stays hidden until a person adds its name to the list.

## Context

- The docs sync (`docs-site/scripts/sync-content.mjs`) builds a page for each `.claude/skills/*/SKILL.md` and each `roles/*/*.md` file at the pinned framework tag.
- These files are instructions for an agent. They hold process steps, bash blocks that the agent runs, marker and hook rules, and CAN and CANNOT lists. They also hold instruction lines such as "Writing: read docs/skills/shared/writing-rule.md before you write a durable artifact."
- Ticket me2resh/apexyard-site#319 asks for pages that show only what a person needs. That is what the skill or role does, when to use it, how to run it and what it gives. The source files must not change.
- The SKILL.md files do not share one shape. At v6.1.0 the 76 skills use 166 different second-level headings. 60 have a "Process" section, 54 have "Rules" and 51 have "Usage".
- The figures from #318 target fenced blocks on the page. Many of these blocks are in a "Process" section.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| **Allowlist of human sections (chosen)** | It fails closed. A new agent section in a release does not show. The list is short and easy to review. | A new human section does not show until a person adds it. A skill with no allowlisted section gets a short page. |
| Denylist of agent sections | Each new human section shows with no change in the site repo. | It fails open. Each release can add a new agent heading, and the page shows it until a person sees it. The list must track 166 headings and each new one. |
| Change the framework files to mark the human part | One source of truth. | It needs a framework release. The ticket keeps the source files out of scope. |

## Decision

Chosen: **allowlist of human sections**.

- `docs-site/scripts/human-content.mjs` holds all rules in one place.
- For a skill, the sync keeps the intro prose and the allowlisted sections. Examples are usage, options, output, when to use, related skills and out of scope. Inside a kept section it removes shell blocks, step sub-sections, agent instruction lines and links to internal agent files.
- For a role, the sync keeps Responsibilities, Interfaces and Handoffs. It adds "When it starts" from the activation table in `.claude/rules/role-triggers.md`. It removes Identity, the CAN and CANNOT lists and the activation mode.
- A fenced block that a figure targets stays on the page. When the sync removes its section, the block moves to an "Example output" or "Examples" section. So each figure keeps its target.
- A skill with no allowlisted section gets a short page: the description, the usage line from `argument-hint` and a note.
- Each skill and role page ends with one link, "Source file on GitHub", to the file at the pinned tag.
- `docs-site/scripts/check-human-pages.mjs` runs in `npm run check`. It fails on agent text: a shell block, a procedure heading, a CAN or CANNOT heading or an instruction line. It names the page, the line and the text.

## Consequences

- Readers see shorter pages. The full agent text is one click away on GitHub.
- A new framework section does not show on the site until a person adds its heading to `SKILL_SECTIONS` or `ROLE_SECTIONS`.
- The line rules are patterns. They can miss an agent instruction with new wording, and they can remove a human line with the same wording. The unit tests in `docs-site/tests/human-content.test.mjs` cover each rule.
- The Markdown copy for "Copy for AI" uses the same short body.

## Artifacts

- Ticket: me2resh/apexyard-site#319
- `docs-site/scripts/human-content.mjs`
- `docs-site/scripts/check-human-pages.mjs`
- `docs-site/tests/human-content.test.mjs`
