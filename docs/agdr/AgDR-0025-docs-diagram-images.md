---
id: AgDR-0025
timestamp: 2026-12-16T10:30:00Z
agent: claude
model: claude-opus-5-5
trigger: user-prompt
status: executed
---

# Docs diagram images and their page hooks live in the site repo

> Some docs pages show text-art or raw diagram source, so readers cannot see the result. I decided to keep the SVG images and the page hooks in the site repo. Each page gets one overview image at the top, and each diagram block gets its own image in its place, with the raw block in a closed details block. Where the framework has a deterministic renderer, the block image is the real output of that renderer at the pinned tag. A committed generator makes these images, and CI fails when they drift. This gives rendered images without a framework release. The cost is that a framework text change can stop the docs sync until a person updates the site map.

## Context

- The apexyard.ai docs come from me2resh/apexyard at the tag that `docs-site/content-map.mjs` pins. `docs-site/scripts/sync-content.mjs` builds each page from that tag.
- Some pages show box-drawing text-art, for example the split-portfolio layout. Some skill pages show raw Mermaid source or describe a diagram with no picture.
- Ticket me2resh/apexyard-site#318 asks for rendered images on these pages, in light mode and in dark mode.
- The first review found that one combined image per page was not enough. Most blocks stayed raw, and a wide image was too small in the content column of about 736 px. The owner asked for one image for each diagram block, in its place, and one overview image at the top of each page.
- People also read the framework docs in a terminal and on GitHub. There, text-art and Mermaid source work and an SVG link does not help.
- A framework release takes a release PR, a tag and a new pin in the site repo.
- The second review asked for real output where a renderer exists. At v6.1.0 these renderers are deterministic:
  - `.claude/skills/_lib-diagram/diagram.py html` makes the HTML view of `/c4` (L1 and L2), `/dfd` and `/feature-diagram`. Python computes the layout. A script in the view draws the SVG scene from it, with no text measurement.
  - `.claude/skills/journey/tests/render_smoke.py` makes the `/journey` map. It writes the SVG in Python.
- At v6.1.0 these skills have no image renderer:
  - `/tech-design` writes Mermaid text only. Mermaid rendering measures text in a browser, so its SVG changes with the fonts on each machine.
  - `/process` writes BPMN XML with layout data (`layout-bpmn.py`). A picture needs an outside BPMN renderer.
  - `/threat-model` writes a markdown catalogue and, optionally, Threat Dragon JSON. Its DFD part is the `/dfd` output.
  - `/c4` discovery output and `/dfd` drift output are agent text.
- The site CI runs on ubuntu runners. No existing workflow installs a browser. `og/render.sh` uses Playwright Chromium on a workstation.

## Options Considered

| Option | Pros | Cons |
|--------|------|------|
| **Images and hooks in the site repo (chosen)** | No framework release is necessary. The framework docs stay text-first for terminal readers. The sync fails when a target block or heading is gone, so drift is visible. | The site repo holds a second view of each diagram. A framework text change can stop the sync until a person updates `FIGURES`. |
| Images in the framework repo docs, referenced from the page text | One copy of each image, next to its text. Each fork gets the images. | It needs a framework release and a new pin. Terminal and GitHub readers get image links in place of text. Site tokens and dark mode do not apply in the framework repo. |
| Both: images in the framework, hooks in the site | The framework owns the image files. The site controls the placement. | Two repos change for one image. The site still needs a new pin for each image change. It has the costs of the two other options. |

### Pipeline for the real-output images

| Option | Pros | Cons |
|--------|------|------|
| **(a) Committed generator with a CI drift check (chosen)** | `npm run diagrams` writes the SVGs from `docs-site/samples/`. The images are in the PR diff, so a reviewer sees each change. The deploy build needs no Python and no browser. CI fails when a committed SVG differs. | A person must run the generator and commit the result after a pin or sample change. One CI job installs a headless browser. |
| (b) Generation in the docs build | The images can never be stale. Nothing extra to commit. | Every build and deploy needs Python and a headless browser. A renderer failure stops a deploy. Image changes do not show in the PR diff. |
| (c) Drawn images only | No new tools. | The images are not the real output, so they can differ from what a skill makes. |

## Decision

Chosen: **images and hooks in the site repo**.

- Images live in `docs-site/public/img/diagrams/`. They use the style, fonts and dark-mode block of `docs-site/public/img/framework-architecture.svg`.
- `FIGURES` in `docs-site/content-map.mjs` lists each image by page slug: source, alt text, caption, size, placement and target.
- `docs-site/scripts/figures.mjs` applies the map in the sync, after each mapped or generated page body exists. It has four placements. The first two are:
  - `top` puts the overview image before the first heading. When the page starts with a text paragraph, the image goes directly after it. An empty page body stops the sync.
  - `replace` puts one image in place of one diagram block. A diagram block is a diagram-language block (for example Mermaid), a box-drawing or ASCII text-art block, or a text output that describes a diagram model. The raw block moves into a closed details block directly under the image. The summary is "Source" for diagram code and "Text version" for text-art and text output.
- A template block with placeholders becomes a filled sample of the same shape. Third-party product names in a block become generic labels in the image, for example "payment provider".
- Each image is at most 1100 px wide, and its body text is at least 15 px, so it reads in the content column. An overview is 2:1 or wider, with a title of 28 px or more and one accent colour.
- Real-output images (`REAL` in `docs-site/scripts/diagrams.mjs`) use pipeline (a):
  - `npm run diagrams` runs the renderer from the framework cache at the pinned tag on each sample. For the HTML view, `playwright-core` 1.66.0 (exact pin, dev dependency) runs the view in headless Chromium. The script copies the scene, its arrow marker and the view's own scene styles into one SVG. The view styles have a dark theme, so these images follow the colour setting.
  - The journey renderer has light colours only. Its image sits on its own light panel and stays light in dark mode.
  - Each generated SVG starts with a marker comment that names the skill, the tool, the tag and the sample. The caption starts with "Output of" and names the tag.
  - A real-output image keeps the size and text styles that the tool gives. Thus some are wider than 1100 px and have small text in the column. The image link opens it at full size.
  - The `diagrams` job in `.github/workflows/docs-check.yml` runs `npm run diagrams:check` on an ubuntu runner and fails on any difference. A run in a Linux container with Python 3.11 gave the same bytes as macOS with Python 3.9 and 3.15.
  - The third placement, `above`, puts an image above a block and keeps the block open. The `/journey` YAML input format uses it.
  - The generator crops each real-output image to its content box with a 20 px margin. Each sample has 3 to 6 nodes. Thus the drift check also covers the crop.
- A template of a file that a skill or a role writes gets a document preview (the fourth placement, `preview`):
  - The preview is HTML in a framed card, not an image. It has a file path label, a filled sample rendered as page HTML, and a caption. The template moves into a closed "Source" block under the card.
  - The samples are in `docs-site/samples/previews/`. `docs-site/scripts/previews.mjs` renders them with the markdown processor of the docs build.
  - Headings in a card become styled paragraphs, so the card adds no table of contents entry and no duplicate anchor. Links become plain text, because they point to sample files.
  - A Mermaid block in a sample becomes the matching image. The `/journey` modal sample is the real output of the pinned renderer.
  - Input formats, config that people edit, and command output are not file templates. They keep their block, and the test lists each with a reason.
- A click on a diagram image opens it in a native modal dialog on the same page (`docs-site/public/diagram-zoom.js`, no dependency). Esc, the close button or a click outside the image closes it, and the focus goes back to the image link. The link to the SVG is the fallback without JS. The open animation runs only when the reader allows motion.
- Skills without a deterministic renderer keep a drawn image. The reason for each is in Context.
- Usage lines, shell code, file-path lists, interactive prompts, confirmation messages and plain report output stay as text.
- The sync stops with an error when a target is missing or matches more than one place. With every feature on, it also stops when a `FIGURES` slug names no page.
- `docs-site/tests/diagram-figures.test.mjs` checks each entry, each SVG file, the synced pages and the built pages. A page in scope without its overview fails the test. A Mermaid or box-drawing block without an image on any synced page fails the test, unless the test lists the page with a reason.

## Consequences

- The images reach staging with the next site deploy. No framework release is necessary.
- A framework change that removes or renames a target makes the sync fail and name the page. A person then updates the target or the image in the same site PR as the new pin.
- The images are a second view of framework content. When a diagram changes in the framework, the site image does not change until a person updates it. The sync detects a missing target, but it cannot detect a changed meaning.
- The images use invented sample content, for example a sample shop and a notes app. They name no client, account, real company or outside product.
- Many images are a second view of framework text. More images means more upkeep when the framework text changes.
- A pin change can change the real output. The CI drift check then fails until a person runs `npm run diagrams` and commits the new images.
- The real output shows what the tool does, including its faults. At v6.1.0 the feature view puts an empty layer first. The layout orders layers by labels such as "screens", but the TSV adapter writes "UI Screens", so a tie falls back to the layer id.
- Some real outputs stay wider than 900 px after the trim. The C4 container view and the DFD need three ranks of 400 px. The feature view gives each of the four layers its own column. Their text is small in the column, so the zoom dialog shows them at full width.
- A preview sample is a second copy of a template shape. When the framework template changes, a person updates the sample. The sync detects only a missing target.
- An image in an `img` element follows the operating system colour setting, not the site theme toggle. Each image has its own background, so it reads on both page themes.

## Artifacts

- Ticket me2resh/apexyard-site#318
- `docs-site/content-map.mjs` (`FIGURES`)
- `docs-site/scripts/figures.mjs`
- `docs-site/scripts/sync-content.mjs`
- `docs-site/scripts/diagrams.mjs` (`REAL`) and `docs-site/samples/`
- `docs-site/scripts/previews.mjs` and `docs-site/samples/previews/`
- `docs-site/public/diagram-zoom.js` and `docs-site/scripts/check-zoom.mjs`
- `.github/workflows/docs-check.yml` (job `diagrams`)
- `docs-site/tests/diagram-figures.test.mjs`
- `docs-site/public/img/diagrams/*.svg`
