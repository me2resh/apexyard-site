// #335: the "How it works" blocks on the standout skill pages, the /orbit and
// /agdr reader text, and the "Planning with ORBIT" section. The map tests
// need no sync. The page tests read the sync output and the build output when
// they exist.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { HOW_IT_WORKS, ORBIT_PLANNING_FIGURE, SECTIONS, SOURCE } from '../content-map.mjs';
import { humanSkill, agentTextProblems, TEXT } from '../scripts/human-content.mjs';
import { checkPage, howItWorksProblems } from '../scripts/check-human-pages.mjs';
import { figureHtml } from '../scripts/figures.mjs';

const ROOT = new URL('../', import.meta.url);
const file = (rel) => new URL(rel, ROOT);
const synced = (slug) => file(`src/content/docs/${slug}.md`);
const built = (slug) => file(`dist/${slug}.html`);
const FENCE = '```';

// The standout skills. /roundtable is not a skill at v6.1.0, so it has no page.
const SKILLS = ['orbit', 'agdr', 'decide', 'debug', 'code-review', 'challenge', 'threat-model', 'handover', 'launch-check', 'codify-rule', 'spike', 'eval-agents'];

// Terms that each block names. Each term must be in the SKILL.md at the tag,
// so a tag change that drops a step fails here. The match ignores case.
const ANCHORS = {
  orbit: ['snapshot', 'reconcile', 'slice', 'validate', 'lint', 'handoff', 'not-verified', 'partially-verified', 'achieved', 'contradicted'],
  agdr: ['local clone', 'gh api', 'frontmatter', 'browse', 'search', 'show', 'stats', 'architecture', 'tech-stack', 'security', 'patterns', 'integrations', 'other'],
  decide: ['options', '2–4', 'because', 'y-statement', '/challenge'],
  debug: ['architecture', 'hypothesis ladder', '3–5', 'confirm', 'refute', 'smallest change', 'same evidence command'],
  'code-review': ['green ci', 'acceptance criterion', 'scenarios', 'important', 'nit', 'pre-existing', 'approved', 'changes requested'],
  challenge: ['steelman', 'hidden assumptions', 'failure modes', 'strongest objections', 'cheaper alternatives', 'what would have to be true', 'advisory'],
  'threat-model': ['dfd', 'entry point', 'trust boundar', 'stride', 'critical', 'mitigation', 'owasp', 'trend'],
  handover: ['clone', 'tech stack', 'type safety', 'module boundaries', 'framework opinionation', 'test coverage signal', 'lint baseline', 'high / moderate / low', 'registry'],
  'launch-check': ['10 dimensions', 'pass', 'warn', 'fail', 'conditional go', 'no-go', 'deep dive'],
  'codify-rule': ['rex missed', 'file:line', 'bucket', 'domain', 'architecture', 'general', 'language', 'what rex flags', "what's not a violation", 'yes / edit / no', 'must flag', '_source:_'],
  spike: ['hypothesis', 'budget', 'kill criteria', 'promote', 'discard', 'memo', 'spike/'],
  'eval-agents': ['labeled pr corpus', 'frozen', 'ground-truth', 'never a prose rubric', 'sanitize', 'contamination', 'caught', 'missed', 'false alarm', 'approve-precision', 'verdict_justified', 'forces warn', 'rex', 'hakim', 'tariq'],
};

const sentences = (s) => s.split(/(?<=[.!?:])\s+(?=[A-Z`/"])/).filter((x) => x.trim());

test('the map has a block for each standout skill', () => {
  assert.deepEqual(Object.keys(HOW_IT_WORKS).sort(), [...SKILLS].sort());
});

for (const name of SKILLS) {
  test(`${name}: the block has one short paragraph and a valid narrow diagram`, () => {
    const h = HOW_IT_WORKS[name];
    assert.ok(h, `${name} has no block`);
    const n = h.text.split(/(?<=[.!?])\s+(?=[A-Z`/])/).length;
    assert.ok(n >= 2 && n <= 4, `${name}: the paragraph has ${n} sentences, not 2 to 4`);
    for (const s of sentences(h.text)) assert.ok(s.split(/\s+/).length <= 25, `${name}: sentence over 25 words: ${s}`);
    assert.ok(!/\n/.test(h.text), 'the paragraph is one line');
    assert.deepEqual(agentTextProblems(h.text), [], `${name}: agent text in the paragraph`);
    const f = h.figure;
    assert.equal(f.src, `img/diagrams/how-${name}.svg`);
    assert.ok(f.alt && f.alt.trim().length > 20, 'the alt text is not empty');
    assert.ok(f.caption && f.caption.trim(), 'the caption is not empty');
    assert.ok(!/[—–]/.test(f.alt + f.caption + h.text), 'no dash characters');
    for (const s of sentences(`${f.alt} ${f.caption}`)) assert.ok(s.split(/\s+/).length <= 25, `sentence over 25 words: ${s}`);
    for (const l of h.sections || []) assert.equal(typeof l, 'string');
    if (h.sections) assert.deepEqual(agentTextProblems(h.sections.join('\n')), [], `${name}: agent text in the extra sections`);
  });
}

// Each site-drawn diagram: the block diagrams and the planning map.
const DRAWN = [...SKILLS.map((n) => HOW_IT_WORKS[n].figure), ORBIT_PLANNING_FIGURE];
for (const f of DRAWN) {
  test(`${f.src} exists and fits a phone screen`, () => {
    const p = file(`public/${f.src}`);
    assert.ok(fs.existsSync(p), `${f.src} does not exist`);
    const svg = fs.readFileSync(p, 'utf8');
    const vb = svg.match(/viewBox="0 0 (\d+) (\d+)"/);
    assert.ok(vb, 'the SVG has a viewBox from 0 0');
    assert.equal(Number(vb[1]), f.width, 'width matches the viewBox');
    assert.equal(Number(vb[2]), f.height, 'height matches the viewBox');
    // A narrow, tall image keeps the text readable at 375 px. The page CSS
    // scales it to the column width (max-width: 100%), so it never scrolls.
    assert.ok(f.width <= 600, 'the diagram is at most 600 wide');
    assert.ok(f.height > f.width, 'the diagram is vertical');
    const sizes = [...svg.matchAll(/font-size="([\d.]+)"/g)].map((m) => Number(m[1]));
    assert.ok(Math.min(...sizes) >= 14, 'no text is smaller than 14 px');
    assert.match(svg, /role="img"/);
    const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
    assert.ok(svg.includes(`aria-label="${esc(f.alt)}"`), 'the SVG label is the alt text');
    assert.ok(svg.includes(`<title>${esc(f.alt)}</title>`), 'the SVG title is the alt text');
    assert.match(svg, /prefers-color-scheme: dark/, 'the SVG has the dark-mode block');
    assert.match(svg, /:root\[data-theme="dark"\]/, 'the SVG follows the site theme toggle');
    assert.doesNotMatch(svg, /<script|<foreignObject|href="http|@import|url\(http/i, 'no script, foreign object or remote resource');
    const style = svg.match(/<style>([\s\S]*?)<\/style>/)[1];
    assert.doesNotMatch(style, /[<>]/, 'the style block has no angle brackets');
    // No beige, cream, terracotta or brown fills or strokes.
    for (const m of svg.matchAll(/#([0-9A-Fa-f]{6})\b/g)) {
      const [r, g, b] = [0, 2, 4].map((i) => parseInt(m[1].slice(i, i + 2), 16));
      const warm = r > b + 24 && g > b && r >= g;
      assert.ok(!warm || /^(B4232C|F48A90|F0767D|F9E8E8|3A2026)$/i.test(m[1]), `warm colour #${m[1]}`);
    }
  });
}

test('the block terms are in each SKILL.md at the pinned tag', (t) => {
  const cache = file(`.cache/apexyard-${SOURCE.tag}/.claude/skills/`);
  if (!fs.existsSync(cache)) return t.skip('no framework cache; run npm run sync first');
  for (const name of SKILLS) {
    const src = fs.readFileSync(new URL(`${name}/SKILL.md`, cache), 'utf8').toLowerCase();
    for (const term of ANCHORS[name]) assert.ok(src.includes(term), `${name}: "${term}" is not in the SKILL.md at ${SOURCE.tag}`);
  }
});

// ---------------------------------------------------------------- placement

const SITE = { how: ['## How it works', '', 'The method in short. It has two sentences.', '', figureHtml('/docs', { src: 'img/diagrams/how-x.svg', width: 480, height: 600, alt: 'An example method.', caption: 'Example.', placement: 'how' })], sections: ['## Extra', '', 'Site reader text.'] };
const SRC = ['# /x', '', 'Makes a sample report.', '', '## Process', '', '### Step 1', '', 'Agent steps.', '', '## Usage', '', FENCE, '/x run', FENCE, '', '## When to use this', '', 'Use it for a sample.'].join('\n');

test('the block goes after the intro and before the first section', () => {
  const out = humanSkill(SRC, { name: 'x', site: SITE }).lines;
  const at = (s) => out.indexOf(s);
  assert.ok(at('Makes a sample report.') < at('## How it works'));
  assert.ok(at('## How it works') < at('## Usage'));
  assert.ok(at('## Usage') < at('## Extra'), 'the extra sections come after Usage');
  assert.ok(at('## Extra') < at('## When to use this'), 'the extra sections come before the next kept section');
  assert.ok(!out.includes(TEXT.noGuide));
});

test('a skill with no kept section and a block shows no "no reader guide" note', () => {
  const src = ['# /y', '', '## Process', '', 'Agent steps.'].join('\n');
  const r = humanSkill(src, { name: 'y', argumentHint: '<a>', site: SITE });
  assert.equal(r.human, true);
  assert.ok(!r.lines.includes(TEXT.noGuide));
  assert.ok(r.lines.indexOf('## How it works') < r.lines.indexOf('## Usage'));
  assert.ok(r.lines.indexOf('## Usage') < r.lines.indexOf('## Extra'));
  assert.deepEqual(humanSkill(src, { name: 'y' }).lines, [TEXT.noGuide], 'without a block the note stays');
});

// ---------------------------------------------------------------- the check

const MAP = { x: { text: 'The method in short. It has two sentences.', figure: { src: 'img/diagrams/how-x.svg' } } };
const page = (body) => body.split('\n');

test('the check passes a page with its block', () => {
  const body = humanSkill(SRC, { name: 'x', site: SITE }).lines.join('\n');
  assert.deepEqual(howItWorksProblems('reference/skills/x', body, MAP), []);
  assert.deepEqual(howItWorksProblems('reference/skills/other', 'No block.', MAP), [], 'a skill outside the map needs no block');
});

test('the check fails when the block, the paragraph, the diagram or the alt text is missing', () => {
  const body = humanSkill(SRC, { name: 'x', site: SITE }).lines.join('\n');
  const slug = 'reference/skills/x';
  assert.match(howItWorksProblems(slug, humanSkill(SRC, { name: 'x' }).lines.join('\n'), MAP).join('\n'), /block is missing/);
  assert.match(howItWorksProblems(slug, body.replace('The method in short. It has two sentences.', 'Other text.'), MAP).join('\n'), /paragraph is missing/);
  assert.match(howItWorksProblems(slug, body.replace(/<figure[^\n]*/, ''), MAP).join('\n'), /diagram img\/diagrams\/how-x\.svg is missing/);
  assert.match(howItWorksProblems(slug, body.replace('alt="An example method."', 'alt=""'), MAP).join('\n'), /no alt text/);
  assert.match(howItWorksProblems(slug, `## Usage\n\nText.\n\n${body}`, MAP).join('\n'), /not the first section/);
  assert.match(howItWorksProblems(slug, `${body}\n\n${TEXT.noGuide}`, MAP).join('\n'), /no reader guide/);
  assert.ok(page(body).length > 3);
});

test('an agent line inside a block fails the check', () => {
  const slug = `reference/skills/${SKILLS[3]}`;
  const h = HOW_IT_WORKS[SKILLS[3]];
  const good = ['## How it works', '', h.text, '', figureHtml('/docs', h.figure), '', `<p class="provenance"><a href="x">${TEXT.sourceLink}</a></p>`].join('\n');
  assert.deepEqual(checkPage(slug, good), []);
  const bad = good.replace(h.text, `${h.text}\n\nAlways run the helper script first.`);
  assert.ok(checkPage(slug, bad).some((p) => /rule for the agent/.test(p)), 'the check names the agent line');
});

// ---------------------------------------------------------------- pages

test('each standout skill page shows its block and passes the reader check', (t) => {
  if (!fs.existsSync(synced('reference/skills/debug'))) return t.skip('no sync output; run npm run sync first');
  for (const name of SKILLS) {
    const slug = `reference/skills/${name}`;
    assert.deepEqual(checkPage(slug, fs.readFileSync(synced(slug), 'utf8')), [], slug);
  }
});

test('the /orbit page lists the eight operations and the planning workflow', (t) => {
  if (!fs.existsSync(synced('reference/skills/orbit'))) return t.skip('no sync output; run npm run sync first');
  const md = fs.readFileSync(synced('reference/skills/orbit'), 'utf8');
  assert.ok(!md.includes(TEXT.noGuide), 'the page shows the "no reader guide" note');
  assert.ok(!md.includes('no reader guide yet'));
  for (const op of ['plan', 'snapshot', 'reconcile', 'slice', 'validate', 'lint', 'status', 'handoff']) assert.match(md, new RegExp(`^\\| \`/orbit ${op}\` \\| .+ \\|$`, 'm'), `operation ${op}`);
  assert.match(md, /^## Planning workflow$/m);
  for (const stage of ['Plan', 'Snapshot', 'Reconcile', 'Slice', 'Validate and hand off']) assert.match(md, new RegExp(`^\\d\\. \\*\\*${stage}\\.\\*\\*`, 'm'), `stage ${stage}`);
});

test('the /agdr page shows the six categories and a worked example', (t) => {
  if (!fs.existsSync(synced('reference/skills/agdr'))) return t.skip('no sync output; run npm run sync first');
  const md = fs.readFileSync(synced('reference/skills/agdr'), 'utf8');
  assert.match(md, /^## Categories$/m);
  for (const c of ['architecture', 'tech-stack', 'security', 'patterns', 'integrations', 'other']) assert.match(md, new RegExp(`^\\| \`${c}\` \\| .+ \\|$`, 'm'), `category ${c}`);
  assert.match(md, /^## Worked example$/m);
  assert.match(md, /^category: architecture$/m, 'the sample record has a category');
  assert.match(md, /^sample-shop\/AgDR-0004 — Send order emails from a background job$/m, 'the sample search output names the record');
  assert.ok(md.indexOf('## Usage') < md.indexOf('## Categories'), 'the categories come after Usage');
});

const PLANNING_SKILLS = ['idea', 'validate-idea', 'write-spec', 'plan-initiative', 'orbit', 'feature', 'task', 'roadmap'];

test('the ORBIT planning page maps planning with ORBIT and links each skill', (t) => {
  if (!fs.existsSync(synced('day-to-day/orbit-planning'))) return t.skip('no sync output; run npm run sync first');
  const md = fs.readFileSync(synced('day-to-day/orbit-planning'), 'utf8');
  const at = md.indexOf('\n## Planning with ORBIT\n');
  assert.ok(at >= 0, 'the section is missing');
  const end = md.indexOf('\n## ', at + 5);
  const sec = md.slice(at, end < 0 ? md.length : end);
  assert.ok(sec.includes(`<img src="/docs/${ORBIT_PLANNING_FIGURE.src}" alt="${ORBIT_PLANNING_FIGURE.alt}"`), 'the diagram with its alt text');
  for (const s of PLANNING_SKILLS) assert.ok(sec.includes(`](/docs/reference/skills/${s})`), `no link to /${s}`);
  for (const s of PLANNING_SKILLS) assert.ok(fs.existsSync(synced(`reference/skills/${s}`)), `/${s} has no page`);
  assert.match(sec, /With ORBIT default planning on, the planning skills end with the next ORBIT step/);
  assert.doesNotMatch(sec, /do not offer the ORBIT step|apexyard\/issues\/2308/);
});

test('the built pages render each block diagram with alt text', (t) => {
  if (!fs.existsSync(built('reference/skills/debug'))) return t.skip('no build output; run npm run build first');
  const pages = [...SKILLS.map((n) => [`reference/skills/${n}`, HOW_IT_WORKS[n].figure]), ['day-to-day/orbit-planning', ORBIT_PLANNING_FIGURE]];
  for (const [slug, f] of pages) {
    const html = fs.readFileSync(built(slug), 'utf8');
    const tag = html.match(new RegExp(`<a href="/docs/${f.src.replace(/\./g, '\\.')}"><img[^>]*src="/docs/${f.src.replace(/\./g, '\\.')}"[^>]*>`));
    assert.ok(tag, `${slug} does not render ${f.src} inside its zoom link`);
    const alt = tag[0].match(/alt="([^"]*)"/);
    assert.ok(alt && alt[1].trim(), `${slug}: ${f.src} has no alt text`);
    if (slug !== 'day-to-day/orbit-planning') assert.match(html, /<h2 id="how-it-works">How it works<\/h2>/, `${slug}: no How it works heading`);
  }
  assert.ok(!fs.readFileSync(built('reference/skills/orbit'), 'utf8').includes('no reader guide yet'));
});

// #346: the install facts of the pinned release, in the source text.
const pages = SECTIONS.flatMap((s) => s.groups.flatMap((g) => g.pages || []));
const ownText = (page) => page.parts.map((p) => p.text || '').join('\n');
const srcPage = (slug, pick = () => true) => pages.find((p) => p.slug === slug && pick(p));
// The architecture page of a site with no paid area, which production publishes.
const startSection = () => ownText(srcPage('quickstart/architecture', (p) => p.featureOff)).split('## What you need to start')[1].split('\n## ')[0];
const rootText = (rel) => fs.readFileSync(file(`../${rel}`), 'utf8').replace(/<\/?[a-z][^<>]*>/g, '').replace(/`/g, '');

test('install: the architecture page names the two folders of a new install', () => {
  const sec = startSection();
  assert.match(sec, /apexyard init/);
  assert.match(sec, /`apexyard`/);
  assert.match(sec, /`apexyard-portfolio`/);
  assert.doesNotMatch(sec, /Fork ApexYard once/);
});

test('install: the architecture page says that the framework folder has no remote', () => {
  assert.match(startSection(), /framework folder has no git remote/);
});

test('install: each start instruction names /onboard first', () => {
  for (const rel of ['index.html', 'index.md.gen', 'llms-full.txt', 'how-it-works.html', 'how-it-works.md.gen', 'skills.html', 'skills.md.gen']) {
    const text = rootText(rel);
    assert.match(text, /[Rr]un \/onboard/, `${rel}: no /onboard step`);
    assert.doesNotMatch(text, /(coding agent and run|[Ii]nstall the CLI[.,] (then )?[Rr]un|To start, run|[Ss]tart with) \/setup/, `${rel}: starts with /setup`);
  }
  assert.match(ownText(srcPage('quickstart/install')), /run `\/onboard`/);
});

test('install: the update page gives a local copy its update command first', () => {
  const first = srcPage('updating/update').parts[0].text || '';
  assert.ok(first.startsWith('## Local copy'), 'the local copy is not first');
  assert.ok(first.includes('`apexyard update --latest`'), 'no update command');
  assert.ok(fs.readFileSync(file('../skill.md'), 'utf8').includes('`apexyard update --latest`'), 'skill.md: no update command');
});

test('install: the Claude Code page gives the site text for the install steps', () => {
  const swap = srcPage('roles-and-agents/claude-code').parts[0].swap || {};
  assert.match(swap['How to install'] || '', /apexyard init/);
});

// Pages from the framework whose file or command steps are for a fork.
const FORK_STEP_PAGES = [
  'portfolio/registry', 'portfolio/split-portfolio', 'reference/configuration/project-config',
  'reference/configuration/onboarding', 'your-rules/handbooks', 'reference/golden-paths/pipelines',
  'day-to-day/status', 'reference/cli',
];
for (const slug of FORK_STEP_PAGES) {
  test(`install: ${slug} starts with the text for a new install`, () => {
    assert.match(srcPage(slug).parts[0].text || '', /new install.*`apexyard/);
  });
}
