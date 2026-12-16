# docs-site

The `/docs` section of the site. Astro Starlight builds it from `me2resh/apexyard` at the tag pinned in `content-map.mjs`. See `docs/agdr/AgDR-0006-docs-sub-build.md`.

## Commands

```bash
cd docs-site
npm ci
npm run build      # sync the source, build, clean links
npm run check      # page counts, links, exclusions, page parts, contrast
npm run preview    # http://127.0.0.1:4321/docs with the site root mounted
npm run lint       # ASD-STE100 lint, report only
npm run lint:strict  # fail on findings in site-owned text
```

## The docs lint

`scripts/lint-docs.mjs` checks the pages against ASD-STE100. Run it after `npm run sync`. All rules are in one data file, `lint/docs-lint-rules.json`:

- Sentence length: at most 20 words in a procedure step (a numbered list item), at most 25 words in other text.
- Passive voice: a form of "be", then up to one adverb, then a past participle. This is a heuristic. It misses passives without "be". It can flag an adjective that ends in -ed.
- Banned words: idioms, vague words and contractions, each with a word to use.
- The em dash.
- Approved phrases: a banned or passive match inside one of these is not a finding.

The framework repository hosts a copy of the rules file at `docs/docs-lint-rules.json`. When the release cache has that copy, the lint uses it. Else it uses the copy in this folder. Use `--rules FILE` to choose a file.

Each finding is one line: `<page>:<line>: <rule>: <detail> [site|framework]`. The line number is in `src/content/docs/<page>.md`. The lint ignores code blocks, inline code, HTML lines and URLs.

Modes:

- No file arguments: lint the generated pages. Strict mode fails on findings in site-owned text only. Site-owned text is each line that matches a string in `content-map.mjs`.
- File arguments: lint those Markdown files. Strict mode fails on all findings.
- `--changed FILE`: a list of `path:line` or `path:start-end` entries. Only findings on those lines are in scope. Strict mode fails on those findings only.
- `--scope-only` prints only the findings in scope. `--summary` prints the counts only.

The build runs the lint in report-only mode. The lint exits 0 and prints a summary count.

- Set `APEXYARD_REPO=/path/to/apexyard` to read the tag from a local clone instead of GitHub.
- Set `DOCS_PRIVATE_TERMS=/path/outside/repo.txt` to add private names to the exclusion check. Keep that file out of this repository.

## Update to a new framework release

1. Change `SOURCE.tag` and `SOURCE.commit` in `content-map.mjs`.
2. Run `npm run build` and `npm run check`.
3. Fix each mapped heading that the build reports as missing.

## Diagram images

`FIGURES` in `content-map.mjs` puts a rendered SVG on a page (#318, `docs/agdr/AgDR-0025-docs-diagram-images.md`). The images are in `public/img/diagrams/`.

- `top`: the overview image for the page. It goes before the first heading, or after the first paragraph when the page starts with text.
- `replace`: the image replaces one diagram block. The raw block moves into a closed details block: "Source" for diagram code (`kind: 'source'`) and "Text version" for text-art and text output (`kind: 'text'`).
- `above`: the image goes directly above one block, and the block stays open. Use it for an input format, such as the `/journey` YAML.
- `preview`: a document card replaces one template of a file that a skill or a role writes. The template moves into a closed "Source" block under the card.

A drawn image is at most 1100 px wide, with body text of 15 px or more.

### Real-output images

Some skills have a deterministic renderer in the framework. For these skills, the image is the real output of that renderer at the pinned tag, made from an invented sample in `samples/`. `REAL` in `scripts/diagrams.mjs` lists them. A real-output image keeps the size and the text styles that the tool gives.

To make the images again, for example after a change to the pin or to a sample:

```bash
npm run sync                                   # gets the framework at the pinned tag
npx playwright-core install --only-shell chromium   # once, for the HTML view
npm run diagrams                               # writes public/img/diagrams/*.svg
```

Commit the changed SVGs. The `diagrams` job in `.github/workflows/docs-check.yml` runs `npm run diagrams:check` and fails when a committed SVG differs. The deploy build does not run the generator.

Each real-output image is cropped to its content with a 20 px margin. The generator does the crop, so the drift check covers it. Keep each sample small: 4 to 6 nodes that still show the shape of the output.

### Document previews

A preview shows a filled sample of an output file as page HTML in a framed card. The card has a small label with the file path and a caption. The samples are in `samples/previews/`. `scripts/previews.mjs` renders each sample with the markdown processor of the docs build. It changes each heading into a styled paragraph, so the card adds no table of contents entry and no anchor. Each Mermaid block in a sample becomes the image that `diagrams` names in the entry. The `/journey` modal sample is the real output of the renderer, which `npm run diagrams` writes.

The sample text is site-owned. Lint it with `node scripts/lint-docs.mjs --strict samples/previews/*.md`. The test runs the same command.

### Click to zoom

`public/diagram-zoom.js` opens a diagram image in a modal dialog on the same page. Esc, the close button or a click outside the image closes it, and the focus goes back to the image link. Without JS, the link opens the SVG. Run `npm run build`, then `npm run check:zoom` for the browser check. The `diagrams` CI job runs it too.

When a target is not on the page, the sync fails and names the page. Update the target in `FIGURES`, then run the build again.
