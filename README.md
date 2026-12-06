# apexyard-site

[![Governed by ApexYard](https://img.shields.io/badge/governed_by-ApexYard-2F6DF6?style=flat-square)](https://github.com/me2resh/apexyard)

The ApexYard marketing and docs site — static HTML on AWS S3 and CloudFront at [apexyard.ai](https://apexyard.ai).

## What's here

Hand-authored HTML pages (`index.html`, `architecture.html`, `skills.html`, `how-it-works.html`, `game.html`) plus Markdown alternates (`.md.gen` files) served as clean `/foo.md` routes for AI agents and tooling that prefer low-token plain text over full HTML. Supporting assets: `robots.txt`, `sitemap.xml`, `llms.txt`, `llms-full.txt`.

## How it deploys

GitHub Actions sync the repo root to S3 and then clear the CloudFront cache. There is no root build step. The `docs-site/` sub-build makes the `/docs` pages.

- **Staging** (`staging.apexyard.ai`, basic auth): a push to `staging` runs `deploy-staging-v2.yml`.
- **Production** (`apexyard.ai`): a push to `main` runs `deploy-aws.yml`. The production job waits for approval on the GitHub `production` environment. It does not upload the staging-only files (`previews.html`, `staging-only.js`). It publishes the `/docs` sub-build and fails when `/docs` does not return 200.

Each deploy copies only the public files into its upload folder with `.github/scripts/public-tree.sh` (an allowlist). Repo tooling such as `.claude/`, `.githooks/`, `CLAUDE.md` and the raw `*.md.gen` files stays off the site. `AGENTS.md` is public. `.github/tests/test-public-tree.sh` checks the list.

Each deploy uploads every `.md.gen` file at its clean `.md` key with the `text/markdown` type. A CloudFront Function serves extensionless paths such as `/game` from the matching `.html` file. The CloudFront distributions, the function and any response headers live in the infrastructure repository, not here.

## Manually maintained content

The primitive counts are hard-coded across `index.html`, `architecture.html`, `skills.html`, the `.md.gen` alternates, `llms.txt`, `llms-full.txt`, and `skill.md`, and are updated by hand on each ApexYard framework release. A cross-repo CI drift-guard that used to keep them honest lives in the apexyard framework repo and cannot run across repos — so refresh these numbers when cutting a new framework release.

### What each count means

Refresh from the framework's released **tag**, not from whatever the last sync said. Copying forward is how the rules count sat at 11 for two releases while the hook count was being kept current — when nobody writes the definition down, each sync only fixes what someone happened to notice.

The block below is **not a transcription** of what the tooling does — it is the tooling. Every definition lives once, in `.github/scripts/derive-counts.sh`, as the text of the command that computes it. That same string is what gets evaluated to derive the number, what `og/render.sh` stamps onto the social cards, what `verify-counts.sh` asserts the pages against, and what is printed here. `test-derive-counts.sh` fails if these characters and `derive-counts.sh --recipes` ever differ, so editing one without the other cannot reach `main`.

Regenerate this block with `.github/scripts/derive-counts.sh --recipes`. Point `REPO` at a clone of the framework and `REF` at the released tag:

<!-- BEGIN derive-counts.sh --recipes — asserted byte-identical by .github/tests/test-derive-counts.sh. Regenerate, don't hand-edit. -->
```bash
REPO=/path/to/apexyard REF=v5.4.0

# skills — directories carrying a SKILL.md
git -C "$REPO" ls-tree -r --name-only "$REF" -- .claude/skills | grep -c '/SKILL\.md$'

# hooks — top-level *.sh only; excludes _lib* helpers and the tests/ subdir
git -C "$REPO" ls-tree --name-only "$REF" -- .claude/hooks/ \
  | sed 's#\.claude/hooks/##' | grep '\.sh$' | grep -vc '^_lib'

# agents — *.md under .claude/agents/
git -C "$REPO" ls-tree -r --name-only "$REF" -- .claude/agents | grep -c '\.md$'

# roles — *.md under roles/, excluding READMEs and premium roles/growth/
git -C "$REPO" ls-tree -r --name-only "$REF" -- roles \
  | grep '\.md$' | grep -v 'README.md' | grep -vc '^roles/growth/'

# rules — *.md under .claude/rules/
git -C "$REPO" ls-tree -r --name-only "$REF" -- .claude/rules | grep -c '\.md$'

# releases — published GitHub Releases (NOT git tags; the two differ).
# Needs network + gh auth, so it is opt-in everywhere: `verify-counts.sh --releases`.
gh api --paginate repos/me2resh/apexyard/releases --jq '.[].tag_name' | grep -c .
```
<!-- END derive-counts.sh --recipes -->

The `v5.4.0` on the first line is illustrative and tracks nothing — pass the tag you actually mean. Or skip the copy-paste entirely: `.github/scripts/derive-counts.sh --print /path/to/apexyard v5.4.0` runs all five tag-derived recipes and prints the numbers.

At **v5.10.0**: 69 skills · 66 hooks · 23 agents · 20 roles · 22 rules · 6 departments · 40 published releases.

Three of those definitions had already drifted between their copies before they were unified, none of them visibly, because none of the differences changed a number at v5.4.0: `og/render.sh` excluded premium `roles/growth/` where the other two did not, this README counted releases with `wc -l` where the verifier used `grep -c .`, and the `sed` above left a dot unescaped. The unified `roles` recipe keeps the exclusion — it is the stricter reading, and it is the one that keeps the published count reproducible by a reader who only has the open framework.

### Check it with one command

Reading the definitions above tells you what the numbers should be. `verify-counts.sh` tells you whether the pages actually say that:

```bash
APEXYARD_REPO=/path/to/apexyard REF=v5.4.0 .github/scripts/verify-counts.sh
APEXYARD_REPO=/path/to/apexyard REF=v5.4.0 .github/scripts/verify-counts.sh --releases  # + the Releases API
```

It exits `0` when every surface agrees, `1` naming each stale claim, and `2` when it cannot derive — if a glob stops matching because the framework layout moved, it refuses outright rather than reporting that a primitive has dropped to zero and inviting you to rewrite every correct page.

The important part is *how* it searches. It does not look for the numbers it expects in a list of files it knows about; it scans every tracked file for `<number> <primitive-noun>` and checks each match. A page added next year with a copied-forward count fails the check without anyone remembering to register it. That is the direct answer to the failure this section already describes — the rules count sat wrong at 11 for two releases because each sync only fixed what someone happened to notice.

A phrase is only matched where it follows the number immediately, so the site's exact wording has to be in the noun lists at the top of the script — `69 active slash commands` is not matched by `slash commands`. When an **unlisted adjective** sits in front of a known noun, the script says so rather than passing quietly:

```
$ sed -i 's/22 rule files/22 core rules/' architecture.html && APEXYARD_REPO=… REF=v5.4.0 .github/scripts/verify-counts.sh
UNVERIFIED [rules]            architecture.html:659  "22 core rules" — no listed phrase matches
OK (with gaps): 60 count claim(s) checked and agreeing with v5.4.0,
                but 1 unverified claim(s) above matched no listed phrase.
```

That does not fail the run — unknown is not the same as wrong — but a clean pass can never quietly mean "the check never looked there". When you see one, add the page's wording to the noun list, or reword the page if it is the odd one out.

**Know what this does not cover.** Three gaps, all deliberate and all worth knowing before you read a clean pass as a full one:

- **An unfamiliar noun.** The sweep is anchored on a *known noun*, so it catches an unfamiliar adjective but not an unfamiliar noun. `11 files`, `11 guides`, `eleven rule files`, and `11&nbsp;rule files` are all silent — neither checked nor reported.
- **`6 departments`** is checked by nothing, and five files state it: `README.md`, `index.html`, `index.md.gen`, `llms.txt`, `llms-full.txt`. Re-derive that list with `git grep -lE '[0-9]+ departments'` before you edit rather than trusting the one written here — a list of hand-edit sites is itself hand-maintained, and missing one is exactly how a count goes stale on a single page. The number is derivable — `git -C "$REPO" ls-tree -d --name-only "$REF" -- roles/ | wc -l` — and has been stable at 6 since v4.4.0, which is why it has never drifted, not why it is safe.
- **The release count** is checked only under `--releases`, and the unverified sweep does not run for it at all, so an unlisted release wording is silent with no signal. That is exactly why `architecture.html` was reworded from `22 files` to `22 rule files` in #69 rather than adding `files` to the rule nouns: `files` is too generic to check safely, so the page was made checkable instead. Prefer that fix when you hit this.

None of this is hypothetical caution. The first version of this script omitted `active slash commands` and left 9 of the 10 skill claims on `skills.html` unchecked while reporting a clean pass — on the page whose entire subject is that count. And the bare `19 files` on `architecture.html` was the same line that had read `11 files` two releases running. Both were found in review, not by the script.

Run it whenever you sync counts, and again before you merge.

Two numbers on the site look like primitive counts but are not, and must be left alone:

- The `55 → 56 hooks` line in the gate-replay terminal on `index.html` counts hook **wiring entries in `.claude/settings.json`** at PR #787's merge commit — a different metric at a fixed point in history. It carries an inline comment saying so.
- `5–20 structured tickets` in the `/tickets-batch` description is a range, not a role count.

When the skill total changes, diff the **names** too — a rename keeps the total right while leaving a dead `/command` on the page:

```bash
git -C "$REPO" ls-tree -r --name-only "$REF" -- .claude/skills \
  | sed -n 's#^\.claude/skills/\(.*\)/SKILL\.md$#\1#p' | sort > /tmp/tag-skills.txt
grep -oE 'class="skill__name">/[a-z0-9-]+' skills.html | sed 's#.*>/##' | sort > /tmp/site-skills.txt
diff /tmp/tag-skills.txt /tmp/site-skills.txt && echo "names match"
```

`verify-counts.sh` checks totals, not names — a rename keeps the total right, so this diff is still a separate step.

### The proof block

The `03 / PROOF` section of `index.html` has one list of figures. Each figure has a checked-in source (#70). `index.md.gen` gives the same figures.

| List | Figures | Source | Check |
|---|---|---|---|
| Framework counts | roles, skills, agents, hooks | `derive-counts.sh`, from a framework release tag | `verify-counts.sh` |

The home page holds no figures from ApexYard building itself (#204).

`test-claims.sh` fails in these conditions:

- A figure, its label or the "Counted on" date differs between the page, `index.md.gen` and the evidence file.
- A figure in the framework list does not name a primitive that `verify-counts.sh` derives.
- A figure is outside the two lists.
- A recipe is not pinned.

To refresh the second list, run each recipe with a new cutoff and a new `dev` commit. Then change the evidence file, `index.html` and `index.md.gen` in one commit. Do not change a figure without its recipe.

Before #171, the block showed a rolling 90-day pull request count and a count of bugs caught before users hit them. No recipe could reproduce them. #171 removed them.

## CI

`.github/workflows/link-check.yml` runs lychee on every PR and weekly to catch broken links in HTML and Markdown files.

`.github/workflows/shell-tests.yml` shellchecks the shell scripts and runs every `.github/tests/test-*.sh` — currently the CloudFront invalidation guard (#48), the count verifier (#69), and the derive library plus its README-sync assertion (#72). It also triggers on `README.md` and `og/render.sh`, because both are now bound to `derive-counts.sh`: a README edit that desyncs the definition block, or a `render.sh` edit that breaks the source, has to fail somewhere.

It still does **not** run on a PR that only edits page content. Counts are therefore verified by running `verify-counts.sh` yourself, not by CI; wiring that to run per-PR needs a decision about cloning the framework repo in CI and pinning the ref.

## Harness marks

`img/harness/` holds the marks for Claude Code (`claudecode`), Cursor (`cursor`), OpenCode (`opencode`) and Pi (`pi`), copied unchanged from simple-icons 16.39.0 (CC0-1.0); each mark remains the property of its owner. simple-icons 16.39.0 has no mark for Codex (OpenAI) or omp. `openai-blossom-black.svg` and `openai-blossom-white.svg` are the official files from OpenAI's logo pack, copied unchanged and shown as images with no mask or filter (#242). The OpenAI Blossom is a trademark of OpenAI, used as provided in OpenAI's logo pack. omp stays as text.

## Feature flags

Add an area name to `SITE_FEATURES` in the staging environment, or to the
repository variable `SITE_FEATURES_PRODUCTION` for live, then run the deploy
again. Initial values: production `build`; staging
`build,gate,readiness,pricing,cockpit`. Both variables must be set BEFORE this PR merges: merging into `staging` starts the staging deploy.
An empty or missing value turns every area off.

The deploy copies and filters the site before upload. Disabled pages and
`data-feature` elements are removed, along with `<!-- feature:pricing -->` …
`<!-- /feature:pricing -->` regions in text and XML. Space-separated names use
ANY: `data-feature="build pricing"` stays when either area is on. A removed
parent removes its children too. Unknown names fail the build.

The v2 staging deploy reads `SITE_FEATURES` from the `staging` environment.
The main-branch staging job in `deploy-aws.yml` has no environment and reads
repository `SITE_FEATURES_PRODUCTION`, mirroring live. Set both variables BEFORE
this PR merges, because merging into `staging` immediately starts its deploy.
Preview builds read repository `SITE_FEATURES`, falling back to all five; they
cannot read the staging environment variable.

ANY tags are for containers with individually tagged children. Split prose by
area; never use ANY to retain a sentence naming disabled products.
`data-feature="build pricing"` and `<!-- feature:build pricing -->` use ANY:
they show when at least one listed area is on. `<!-- feature-all:build pricing -->`
shows only when every listed area is on. `<!-- feature-off:build pricing -->`
shows when at least one listed area is off, including the all-off state.
Close regions with the same mode and names: `<!-- /feature-all:build pricing -->`
or `<!-- /feature-off:build pricing -->`. Nest tags to require another area.
For example, `<!-- feature-off:gate readiness --><!-- feature:build -->Build guides your agents.<!-- /feature:build --><!-- /feature-off:gate readiness -->`
shows only when Build is on and Gate or Readiness is off. The only HTML feature
attribute is `data-feature`; ALL and off modes use comment regions.
Keep these markers outside inline scripts. The game reads tagged HTML copy.

The filter keeps `docs/`, including built docs and their search index. Each site
sync excludes `docs/*`; the v2 deploy uploads built docs separately. The filter
excludes `docs-site/`, `handbooks/`, OG templates and repository README/AGENTS files.
The empty and single-area tests scan published text, metadata, links and filenames.
HTML attribute identifiers are not product mentions. Lowercase `build` is a verb
or compilation noun. Exact generic exceptions are “Build the loop”, “Build a
level header”, “Build a working prompt”, “Build-only verify”, “Build, under
governance” and “Apple's gate”. No other capitalised Build or case-insensitive
Gate, Readiness, Pricing or Cockpit word is exempt.
The all-on content test detects filtering loss against the current source,
excluding feature-off alternatives; it does not guard against source edits.
Bare/empty feature attributes, tagged non-void self-closing HTML and malformed
feature region names fail the filter.

Disabled Gate output also omits its check screenshot and dashboard/evidence SVGs.
The architecture OG card is omitted unless Gate and Readiness are both enabled.

## Shared menu and footer (#256)

`.github/chrome/header.partial` and `footer.partial` own the public page chrome.
Run `python3 .github/scripts/shared-chrome.py` after editing either partial;
the script writes the marked regions in the checked-in HTML. There is no
runtime fetch, so the menu and footer work before JavaScript loads. CI and
the deploy/preview build steps run the same script with `--check` before
feature filtering. This keeps the deployed markup identical to the partials,
subject to the existing feature flags. `site.css` owns the responsive layout.

`.github/tests/test-shared-chrome.sh` checks every published root and ApexDock
HTML page, reads `.github/chrome/exemptions.json`, and proves that a changed
footer fails with the page name. The exemptions are:

- `game.html`: the full-screen game keeps its game controls and compact footer.
- `apexdock/index.html`: the download page keeps its ApexDock navigation and footer.
- `apexdock/onboarding/index.html`: onboarding keeps its task navigation.
- `docs-site/**`: the separate docs build owns its navigation and footer.

Architecture keeps its redirect and uses the shared chrome in its fallback.
OG templates are render inputs rather than published pages.
