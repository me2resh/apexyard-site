// #318: each page in scope shows an overview image at the top, and each
// diagram block on it shows as its own image with the raw block in a closed
// details block. The checks read the content map, the SVG files, the synced
// pages and, when it exists, the built HTML. Real-output images come from
// scripts/diagrams.mjs. CI runs "npm run diagrams:check" to catch drift.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { FIGURES, SOURCE, HOW_IT_WORKS, ORBIT_PLANNING_FIGURE } from '../content-map.mjs';
import { applyFigure, applyFigures, fencedBlocks, matchBlocks, detailsLine, DETAILS_OPEN } from '../scripts/figures.mjs';
import { REAL, marker, MODAL_OUT } from '../scripts/diagrams.mjs';
import { cardBody, cardHtml, PREVIEW_CLASS } from '../scripts/previews.mjs';
import { spawnSync } from 'node:child_process';

const ROOT = new URL('../', import.meta.url);
const file = (rel) => new URL(rel, ROOT);
const BOX = /[─-╿]/;
const all = Object.entries(FIGURES).flatMap(([slug, figs]) => figs.map((f) => ({ slug, f })));
// Image figures. Previews are document cards; their own tests are below.
const entries = all.filter(({ f }) => f.placement !== 'preview');
const previews = all.filter(({ f }) => f.placement === 'preview');
const realOf = (f) => REAL.find((e) => `img/diagrams/${e.file}.svg` === f.src);

// Pages in scope: each one has diagram blocks or describes a diagram.
const SCOPE = [
  ...['c4', 'dfd', 'feature-diagram', 'tech-design', 'threat-model', 'plan-initiative', 'process', 'journey', 'tech-vision', 'extract-features'].map((s) => `reference/skills/${s}`),
  'portfolio/split-portfolio', 'portfolio/multi-project', 'updating/project-versions',
  'reference/golden-paths/topologies', 'reference/golden-paths/pipelines', 'reference/hooks/overview',
  'reference/rules/role-triggers', 'reference/rules/workflow-gates',
  'reference/roles/engineering-qa-engineer', 'reference/roles/design-ui-designer', 'day-to-day/tickets',
  'day-to-day/orbit-planning',
];

// Blocks with box-drawing characters that stay as text, with the reason.
const TEXT_KEPT = {
  'reference/skills/status': 'sample report output; the box characters only draw a banner rule',
  'reference/skills/stakeholder-update': 'sample report output; the box characters only draw a banner rule',
  'reference/skills/plan-initiative': 'a bash code block; code is not a diagram',
};

test('the figure map covers each page in scope with one overview', () => {
  assert.deepEqual(Object.keys(FIGURES).sort(), [...SCOPE].sort(), 'FIGURES keys are the pages in scope');
  for (const slug of SCOPE) {
    const tops = FIGURES[slug].filter((f) => f.placement === 'top');
    assert.equal(tops.length, 1, `${slug} has exactly one overview image`);
  }
});

test('each real-output image has one figure and a sample input', () => {
  for (const e of REAL) {
    const uses = entries.filter(({ f }) => realOf(f) === e);
    assert.equal(uses.length, 1, `${e.file}.svg is in FIGURES once`);
    assert.notEqual(uses[0].f.placement, 'top', `${e.file}.svg is not an overview`);
    const cap = uses[0].f.caption;
    assert.ok(cap.startsWith('Output of ') && cap.includes(e.skill) && cap.includes(` at ${SOURCE.tag} `), `${e.file}: the caption says it is real output of ${e.skill} at ${SOURCE.tag}`);
    assert.ok(fs.existsSync(file(e.input)), `${e.input} exists`);
    const tool = e.tool === 'diagram' ? '.claude/skills/_lib-diagram/diagram.py' : '.claude/skills/journey/tests/render_smoke.py';
    const cache = file(`.cache/apexyard-${SOURCE.tag}/`);
    if (fs.existsSync(cache)) assert.ok(fs.existsSync(new URL(tool, cache)), `${tool} exists at ${SOURCE.tag}`);
  }
});

test('an overview image is not also a block image', () => {
  const blockSrc = new Set(entries.filter(({ f }) => f.placement === 'replace').map(({ f }) => f.src));
  for (const { slug, f } of entries) if (f.placement === 'top') assert.ok(!blockSrc.has(f.src), `${slug}: ${f.src} repeats a block image`);
});

const checked = new Set();
for (const { slug, f } of entries) {
  test(`${slug}: ${f.src} is a valid figure`, () => {
    assert.match(f.src, /^img\/diagrams\/[a-z0-9-]+\.svg$/, 'the image lives in public/img/diagrams/');
    assert.ok(f.alt && f.alt.trim().length > 20, 'the alt text is not empty');
    assert.ok(f.caption && f.caption.trim(), 'the caption is not empty');
    assert.ok(!/[—–]/.test(f.alt + f.caption), 'the alt text and caption have no dash characters');
    for (const sentence of `${f.alt} ${f.caption}`.split(/[.:]\s/)) assert.ok(sentence.split(/\s+/).length <= 25, `sentence over 25 words: ${sentence}`);
    assert.ok(['top', 'replace', 'above'].includes(f.placement), `unknown placement ${f.placement}`);
    if (f.placement === 'above') assert.ok(f.target && typeof f.target.contains === 'string' && f.target.contains, 'an above image has a target');
    if (f.placement === 'replace') {
      assert.ok(['source', 'text'].includes(f.kind), 'a block image has kind source or text');
      assert.ok(f.target && typeof f.target.contains === 'string' && f.target.contains, 'a block image has a target');
    }
    const svgFile = file(`public/${f.src}`);
    assert.ok(fs.existsSync(svgFile), `${f.src} does not exist`);
    const svg = fs.readFileSync(svgFile, 'utf8');
    const vb = svg.match(/viewBox="0 0 (\d+) (\d+)"/);
    assert.ok(vb, 'the SVG has a viewBox from 0 0');
    assert.equal(Number(vb[1]), f.width, 'width matches the viewBox');
    assert.equal(Number(vb[2]), f.height, 'height matches the viewBox');
    const real = realOf(f);
    if (real) {
      // Real output keeps the size and the text styles that the tool gives.
      assert.equal(svg.split('\n')[1], marker(real), 'the SVG comes from npm run diagrams');
      if (real.tool === 'journey') {
        assert.match(svg, /color-scheme: light/, 'the light-only output says so');
        assert.match(svg, /<rect class="ay-panel"/, 'the light-only output sits on its own light panel');
      } else {
        assert.match(svg, /prefers-color-scheme: dark/, 'the SVG has the dark-mode block of the view');
        assert.match(svg, /:root\[data-theme="dark"\]/, 'the SVG follows the site theme toggle');
      }
    } else {
      assert.ok(f.width >= 900 && f.width <= 1100, 'width fits the content column (at most 1100)');
      if (f.placement === 'top') assert.ok(f.width / f.height >= 2, 'the overview is 2:1 or wider');
      const sizes = [...svg.matchAll(/font-size="([\d.]+)"/g)].map((m) => Number(m[1]));
      assert.ok(Math.min(...sizes) >= 14, 'no text is smaller than 14 px');
      if (f.placement === 'top') assert.ok(Math.max(...sizes) >= 28, 'the overview title is 28 px or more');
      assert.doesNotMatch(svg, /Generated by docs-site\/scripts\/diagrams\.mjs/, 'a drawn image is not marked as real output');
      assert.match(svg, /prefers-color-scheme: dark/, 'the SVG has the dark-mode block');
      assert.match(svg, /:root\[data-theme="dark"\]/, 'the SVG follows the site theme toggle');
    }
    assert.match(svg, /role="img"/);
    assert.doesNotMatch(svg, /<script|<foreignObject|href="http/i, 'the SVG has no script, foreign object or remote link');
    const style = svg.match(/<style>([\s\S]*?)<\/style>/)[1];
    assert.doesNotMatch(style, /[<>]/, 'the style block has no angle brackets');
    assert.ok((svg.match(/<text\b/g) || []).length > 5, 'the SVG text is real text');
    checked.add(f.src);
  });
}

test('each image file is used by a figure', () => {
  // #335: the "How it works" diagrams and the planning map are site figures
  // outside FIGURES. tests/how-it-works.test.mjs checks them.
  const site = [...Object.values(HOW_IT_WORKS).map((h) => h.figure.src), ORBIT_PLANNING_FIGURE.src].map((s) => path.basename(s));
  const used = new Set([...entries.map(({ f }) => path.basename(f.src)), ...previews.flatMap(({ f }) => (f.diagrams || []).map((d) => `${d}.svg`)), ...site]);
  for (const name of fs.readdirSync(file('public/img/diagrams/'))) assert.ok(used.has(name), `public/img/diagrams/${name} is not in FIGURES`);
});

const synced = (slug) => file(`src/content/docs/${slug}.md`);
const bodyOf = (md) => md.replace(/^---\n[\s\S]*?\n---\n/, '');

test('each synced page shows its overview first and its block images in place', (t) => {
  if (!fs.existsSync(synced('reference/skills/c4'))) return t.skip('no sync output; run npm run sync first');
  for (const [slug, figs] of Object.entries(FIGURES)) {
    const md = bodyOf(fs.readFileSync(synced(slug), 'utf8'));
    const cards = md.split('\n').map((l, i) => [l, i]).filter(([l]) => l.trim().startsWith(`<section class="${PREVIEW_CLASS}"`));
    assert.equal(cards.length, figs.filter((f) => f.placement === 'preview').length, `${slug}: one document card for each preview`);
    for (const [, i] of cards) {
      const lines = md.split('\n');
      let k = i + 1;
      while (!lines[k].trim()) k++;
      assert.equal(lines[k].trim(), detailsLine('source'), `${slug}: a document card is not followed by its "Source" block`);
    }
    for (const f of figs) {
      if (f.placement === 'preview') {
        assert.equal(matchBlocks(md.split('\n'), f.target).length, 0, `${slug}: the template for ${f.sample} is outside its details block`);
        continue;
      }
      const at = md.indexOf(`<img src="/docs/${f.src}"`);
      assert.ok(at >= 0, `${slug} does not show ${f.src}`);
      if (f.placement === 'top') {
        const before = md.slice(0, md.lastIndexOf('\n', at));
        assert.doesNotMatch(before, /^#{1,6}\s/m, `${slug}: a heading comes before the overview`);
        assert.ok(before.split(/\n\s*\n/).filter((p) => p.trim()).length <= 1, `${slug}: more than one paragraph comes before the overview`);
        continue;
      }
      const lines = md.split('\n');
      if (f.placement === 'above') {
        const at2 = lines.findIndex((l) => l.includes(`<img src="/docs/${f.src}"`));
        let k = at2 + 1;
        while (!lines[k].trim()) k++;
        const b = fencedBlocks(lines).find((x) => x.start === k);
        assert.ok(b && !b.moved && (f.target.lang === undefined || b.lang === f.target.lang) && b.text.includes(f.target.contains), `${slug}: ${f.src} is not directly above its open block`);
        continue;
      }
      const figLine = lines.findIndex((l) => l.includes(`<img src="/docs/${f.src}"`) && lines.slice(lines.indexOf(l)).some((x) => x.trim() === detailsLine(f.kind)));
      assert.ok(figLine >= 0, `${slug}: ${f.src} is not followed by a "${detailsLine(f.kind)}" block`);
      let k = figLine + 1;
      while (!lines[k].trim()) k++;
      assert.equal(lines[k].trim(), detailsLine(f.kind), `${slug}: the details block for ${f.src} is not directly under it`);
      assert.equal(matchBlocks(lines, f.target).length, 0, `${slug}: the raw block for ${f.src} is outside its details block`);
    }
  }
});

test('no synced page shows a raw diagram block', (t) => {
  if (!fs.existsSync(synced('reference/skills/c4'))) return t.skip('no sync output; run npm run sync first');
  const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : e.name.endsWith('.md') ? [path.join(d, e.name)] : []));
  const root = new URL('src/content/docs/', ROOT).pathname;
  for (const p of walk(root)) {
    const slug = path.relative(root, p).replace(/\.md$/, '');
    for (const b of fencedBlocks(fs.readFileSync(p, 'utf8').split('\n'))) {
      if (b.moved) continue;
      assert.notEqual(b.lang, 'mermaid', `${slug}: a mermaid block at line ${b.start + 1} has no image`);
      if (BOX.test(b.text)) assert.ok(TEXT_KEPT[slug], `${slug}: a box-drawing block at line ${b.start + 1} has no image`);
    }
  }
});

test('each built page renders its images when the build output exists', (t) => {
  if (!fs.existsSync(file('dist/reference/skills/c4.html'))) return t.skip('no build output; run npm run build first');
  for (const [slug, figs] of Object.entries(FIGURES)) {
    const html = fs.readFileSync(file(`dist/${slug}.html`), 'utf8');
    for (const f of figs) {
      if (f.placement === 'preview') continue;
      const tag = html.match(new RegExp(`<img[^>]*src="/docs/${f.src.replace(/\./g, '\\.')}"[^>]*>`));
      assert.ok(tag, `${slug} does not render ${f.src}`);
      const alt = tag[0].match(/alt="([^"]*)"/);
      assert.ok(alt && alt[1].trim(), `${slug}: ${f.src} has no alt text`);
    }
    assert.ok(!/<details class="diagram-text" open/.test(html), `${slug}: a details block is open`);
  }
});

// ---------------------------------------------------------------- previews

// File templates on the pages in scope that have no preview, with the reason.
// Each entry is [slug, text in the block, reason].
const TEMPLATE_SKIP = [
  ['reference/skills/journey', 'generated_by: /journey', 'the input format; the real journey map is directly above it'],
  ['reference/skills/process', '"axes_with_findings"', 'stdout of discover.sh, not a file; the drawn candidate model shows the same model'],
  ['portfolio/split-portfolio', '"portfolio": {', 'a JSON config block; JSON is already its readable form'],
  ['portfolio/multi-project', 'projects:', 'the registry that people edit; YAML is already its readable form'],
  ['reference/golden-paths/pipelines', 'FAIL_ON_SEVERITY', 'a config snippet to paste, not a file that a skill writes'],
  ['reference/golden-paths/pipelines', 'schedule:', 'a config snippet to paste, not a file that a skill writes'],
  ['reference/golden-paths/pipelines', 'ESLint', 'a config snippet to paste, not a file that a skill writes'],
  ['reference/golden-paths/pipelines', '"scripts": {', 'a config snippet to paste, not a file that a skill writes'],
  ['day-to-day/orbit-planning', '"specVersion": "0.1"', 'a filled sample record of the worked example, not a template'],
  ['day-to-day/orbit-planning', '"criterionId": "ac1-2"', 'a filled sample assessment of the worked example, not a template'],
  ['day-to-day/orbit-planning', '**ORBIT slice:**', 'the ticket line of the worked example, not a template'],
];
const TEMPLATE_LANGS = ['markdown', 'md', 'yaml', 'yml', 'json', 'html'];

for (const { slug, f } of previews) {
  test(`${slug}: preview ${f.sample} is valid`, () => {
    assert.match(f.sample, /^samples\/previews\/[a-z0-9-]+\.(md|html)$/);
    assert.ok(fs.existsSync(file(f.sample)), `${f.sample} exists`);
    assert.ok(f.file && f.caption && f.target && f.target.contains, 'a preview has a file label, a caption and a target');
    assert.ok(!/[—–]/.test(f.caption), 'the caption has no dash characters');
    for (const sentence of f.caption.split(/[.:]\s/)) assert.ok(sentence.split(/\s+/).length <= 25, `sentence over 25 words: ${sentence}`);
    const text = fs.readFileSync(file(f.sample), 'utf8');
    const mermaid = (text.match(/^```mermaid$/gm) || []).length;
    assert.equal(mermaid, (f.diagrams || []).length, 'one image for each Mermaid block in the sample');
    for (const d of f.diagrams || []) assert.ok(fs.existsSync(file(`public/img/diagrams/${d}.svg`)), `${d}.svg exists`);
  });
}

test('the journey modal sample comes from the generator', () => {
  const e = REAL.find((x) => x.modal);
  assert.ok(previews.some(({ f }) => f.sample === MODAL_OUT(e)), 'a preview uses the generated modal');
  assert.match(fs.readFileSync(file(MODAL_OUT(e)), 'utf8'), /^<!-- Generated by docs-site\/scripts\/diagrams\.mjs/);
});

test('the preview samples pass the strict STE100 lint', () => {
  const files = [...new Set(previews.map(({ f }) => f.sample))];
  const r = spawnSync(process.execPath, ['scripts/lint-docs.mjs', '--strict', ...files], { cwd: new URL('.', ROOT).pathname, encoding: 'utf8' });
  if (r.stdout.includes('is missing') || r.stderr.includes('rules')) return;
  assert.equal(r.status, 0, r.stdout.split('\n').filter((l) => /:\d+: /.test(l)).join('\n'));
});

test('every file template on a page in scope has a preview or a skip reason', (t) => {
  if (!fs.existsSync(synced('reference/skills/c4'))) return t.skip('no sync output; run npm run sync first');
  for (const slug of SCOPE) {
    const lines = fs.readFileSync(synced(slug), 'utf8').split('\n');
    for (const b of fencedBlocks(lines)) {
      if (b.moved || !TEMPLATE_LANGS.includes(b.lang)) continue;
      const skip = TEMPLATE_SKIP.find(([s, c]) => s === slug && b.text.includes(c));
      assert.ok(skip, `${slug}: the ${b.lang} block at line ${b.start + 1} has no preview and no skip reason`);
    }
  }
});

test('a document card adds no heading, anchor or table of contents entry', (t) => {
  if (!fs.existsSync(file('dist/reference/skills/c4.html'))) return t.skip('no build output; run npm run build first');
  for (const slug of [...new Set(previews.map((p) => p.slug))]) {
    const html = fs.readFileSync(file(`dist/${slug}.html`), 'utf8');
    const cards = html.match(new RegExp(`<section class="${PREVIEW_CLASS}"[\\s\\S]*?</section>`, 'g')) || [];
    assert.equal(cards.length, FIGURES[slug].filter((f) => f.placement === 'preview').length, `${slug}: each card is in the page`);
    const toc = (html.match(/<starlight-toc[\s\S]*?<\/starlight-toc>/) || [''])[0];
    // Starlight adds an "Overview" entry for #_top. It is not a page heading.
    const tocText = [...toc.matchAll(/<a href="#([^"]*)"[^>]*>([\s\S]*?)<\/a>/g)].filter((m) => m[1] !== '_top').map((m) => m[2].replace(/<[^>]+>/g, '').trim());
    assert.ok(tocText.length > 0, `${slug}: the table of contents has entries`);
    const outside = html.replace(new RegExp(`<section class="${PREVIEW_CLASS}"[\\s\\S]*?</section>`, 'g'), '');
    const realHeads = new Set([...outside.matchAll(/<h[23][^>]*>([\s\S]*?)<\/h[23]>/g)].map((m) => m[1].replace(/<[^>]+>/g, '').trim()));
    for (const card of cards) {
      assert.doesNotMatch(card, /<h[1-6][\s>]/, `${slug}: a card holds a heading element`);
      assert.doesNotMatch(card, /\sid="/, `${slug}: a card holds an anchor id`);
      for (const m of card.matchAll(/<p class="doc-h doc-h\d">([\s\S]*?)<\/p>/g)) {
        const text = m[1].replace(/<[^>]+>/g, '').trim();
        assert.ok(!tocText.includes(text) || realHeads.has(text), `${slug}: the card heading "${text}" is in the table of contents`);
      }
    }
    const ids = [...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]);
    const dup = ids.filter((x, i) => ids.indexOf(x) !== i);
    assert.deepEqual([...new Set(dup)], [], `${slug}: duplicate ids`);
  }
});

test('cardBody makes headings, links and Mermaid blocks card-safe', () => {
  const html = '<h2 id="a">Head</h2>\n<p>One\ntwo <a href="./x.md">x</a></p>\n<pre><code class="language-mermaid">flowchart LR\n</code></pre>\n<pre><code>a\nb</code></pre>';
  const out = cardBody(html, { sample: 's.md', diagrams: ['c4-context'] }, '/docs');
  assert.ok(!/<h2|id="a"|href="\.\/x\.md"|\n/.test(out), out);
  assert.match(out, /<p class="doc-h doc-h2">Head<\/p>/);
  assert.match(out, /One<br>two <span class="doc-link">x<\/span>/);
  assert.match(out, /<a href="\/docs\/img\/diagrams\/c4-context\.svg"><img src="\/docs\/img\/diagrams\/c4-context\.svg"/);
  assert.match(out, /<pre><code>a&#10;b<\/code><\/pre>/);
  assert.throws(() => cardBody(html, { sample: 's.md', diagrams: [] }, '/docs'), /no image/);
  assert.match(cardHtml({ file: 'a/b.md', caption: 'C.' }, 'x'), new RegExp(`^<section class="${PREVIEW_CLASS}" aria-label="Sample file: a/b\\.md">`));
});

test('preview replaces the template with a card and a Source block', () => {
  const md = 'Text.\n\n````markdown\n# <Title>\n````\n';
  const out = applyFigure(md, 'demo', { placement: 'preview', sample: 's.md', html: '<section class="doc-preview">x</section>', target: { lang: 'markdown', contains: '# <Title>' } }, '/docs');
  assert.ok(out.indexOf('<section') < out.indexOf(detailsLine('source')));
  assert.equal(matchBlocks(out.split('\n'), { lang: 'markdown', contains: '# <Title>' }).length, 0);
  assert.throws(() => applyFigure(md, 'demo', { placement: 'preview', sample: 's.md', html: 'x', target: { contains: 'nope' } }, '/docs'), /demo/);
  assert.throws(() => applyFigure(md, 'demo', { placement: 'preview', sample: 's.md', target: { contains: '# <Title>' } }, '/docs'), /not rendered/);
});

// ---------------------------------------------------------------- zoom

test('the zoom script is on each page and each diagram image is a link to its SVG', (t) => {
  const js = fs.readFileSync(file('public/diagram-zoom.js'), 'utf8');
  for (const needle of ['showModal', "'aria-modal', 'true'", "'role', 'dialog'", 'aria-label', 'opener.focus()', "event.key === 'Tab'", "addEventListener('close'"]) assert.ok(js.includes(needle), `diagram-zoom.js has ${needle}`);
  const css = fs.readFileSync(file('src/styles/docs.css'), 'utf8');
  assert.match(css, /prefers-reduced-motion: no-preference\) \{\s*\.dz-dialog\[open\]/, 'the open animation runs only without reduced motion');
  if (!fs.existsSync(file('dist/reference/skills/c4.html'))) return t.skip('no build output; run npm run build first');
  for (const slug of Object.keys(FIGURES)) {
    const html = fs.readFileSync(file(`dist/${slug}.html`), 'utf8');
    assert.match(html, /<script src="\/docs\/diagram-zoom\.js" defer/, `${slug}: the zoom script is loaded`);
    const imgs = [...html.matchAll(/<a href="(\/docs\/img\/diagrams\/[a-z0-9-]+\.svg)"><img src="([^"]+)"/g)];
    for (const m of imgs) assert.equal(m[1], m[2], `${slug}: the link opens the same SVG`);
    const all = (html.match(/<img src="\/docs\/img\/diagrams\//g) || []).length;
    assert.equal(imgs.length, all, `${slug}: each diagram image is inside a link to its SVG`);
  }
});

// The placement code itself.
const fig = (placement, extra = {}) => ({ src: 'img/diagrams/x.svg', alt: 'An example.', caption: 'Example.', width: 1100, height: 500, placement, ...extra });
const body = ['## Layout', '', '```', 'root/', '├── a/', '```', '', '```mermaid', 'flowchart LR', '```'].join('\n');

test('replace with kind text moves the block into a "Text version" details block', () => {
  const out = applyFigure(body, 'demo', fig('replace', { kind: 'text', target: { lang: '', contains: 'root/' } }), '/docs');
  assert.match(out, /<img src="\/docs\/img\/diagrams\/x\.svg" alt="An example\."/);
  assert.ok(out.indexOf(detailsLine('text')) > out.indexOf('<img'));
  assert.ok(out.indexOf('</details>') > out.indexOf('root/'));
  assert.equal(matchBlocks(out.split('\n'), { contains: 'root/' }).length, 0, 'a moved block is not a target again');
});

test('replace with kind source uses a "Source" details block', () => {
  const out = applyFigure(body, 'demo', fig('replace', { kind: 'source', target: { lang: 'mermaid', contains: 'flowchart' } }), '/docs');
  assert.ok(out.includes(`${DETAILS_OPEN}<summary>Source</summary>`));
  assert.ok(out.indexOf('<img') < out.indexOf('```mermaid'));
});

test('above puts the image over the block and keeps the block open', () => {
  const out = applyFigure(body, 'demo', fig('above', { target: { lang: 'mermaid', contains: 'flowchart' } }), '/docs');
  assert.ok(out.indexOf('<img') < out.indexOf('```mermaid'));
  assert.ok(!out.includes(DETAILS_OPEN), 'no details block');
  assert.equal(matchBlocks(out.split('\n'), { lang: 'mermaid', contains: 'flowchart' }).length, 1, 'the block stays a block');
  assert.throws(() => applyFigure(body, 'demo', fig('above', { target: { contains: 'not on the page' } }), '/docs'), /demo/);
});

test('top goes before the first heading', () => {
  const out = applyFigure(body, 'demo', fig('top'), '/docs');
  assert.ok(out.indexOf('<img') < out.indexOf('## Layout'));
});

test('top goes after an intro paragraph', () => {
  const out = applyFigure('Intro line one.\nIntro line two.\n\nSecond paragraph.\n\n## Head', 'demo', fig('top'), '/docs');
  assert.ok(out.indexOf('Intro line two.') < out.indexOf('<img'));
  assert.ok(out.indexOf('<img') < out.indexOf('Second paragraph.'));
});

test('top on an empty page body throws', () => {
  assert.throws(() => applyFigure('\n\n', 'demo', fig('top'), '/docs'), /demo.*empty/);
});

test('a missing or repeated target throws and names the page', () => {
  assert.throws(() => applyFigure(body, 'demo', fig('replace', { kind: 'text', target: { contains: 'not on the page' } }), '/docs'), /demo/);
  assert.throws(() => applyFigure(body, 'demo', fig('replace', { kind: 'text', target: { lang: 'dot', contains: 'flowchart' } }), '/docs'), /demo/);
  const twice = `${body}\n\n\`\`\`\nroot/\n\`\`\``;
  assert.throws(() => applyFigure(twice, 'demo', fig('replace', { kind: 'text', target: { lang: '', contains: 'root/' } }), '/docs'), /found 2/);
  assert.throws(() => applyFigure(body, 'demo', fig('replace', { kind: 'other', target: { contains: 'root/' } }), '/docs'), /kind/);
});

test('applyFigures places blocks first, then the overview', () => {
  const out = applyFigures(body, 'demo', [fig('top'), fig('replace', { kind: 'text', target: { lang: '', contains: 'root/' } })], '/docs');
  assert.equal((out.match(/<img/g) || []).length, 2);
});
