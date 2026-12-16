// #319: the skill and role pages show only the human part of the source.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { humanSkill, humanRole, triggerSignals, agentTextProblems, plainHeading, TEXT, SKILL_SECTIONS } from '../scripts/human-content.mjs';
import { checkPage } from '../scripts/check-human-pages.mjs';
import { applyFigures } from '../scripts/figures.mjs';

const ROOT = new URL('../', import.meta.url).pathname;
const FENCE = '```';

const SKILL = [
  'Writing: read docs/skills/shared/writing-rule.md before you write a durable artifact.',
  '',
  '# /sample: Do a sample thing',
  '',
  'Makes a sample report for a project.',
  '',
  'Read `.claude/rules/x.md` before you start.',
  '',
  '## Path resolution',
  '',
  `${FENCE}bash`,
  'source .claude/hooks/_lib-portfolio-paths.sh',
  FENCE,
  '',
  '## Usage',
  '',
  FENCE,
  '/sample my-app          # one project',
  FENCE,
  '',
  `${FENCE}bash`,
  'bash .claude/skills/sample/run.sh',
  FENCE,
  '',
  'Writing: read docs/skills/shared/writing-rule.md before you write a durable artifact.',
  'Use AskUserQuestion to pick the project.',
  'See [the helper](../../hooks/_lib-portfolio-paths.sh) and [the rule](../../rules/x.md).',
  '',
  '### Step 2: Write the marker',
  '',
  'Write the active-issue-skill marker.',
  '',
  '## Process',
  '',
  '### 1. Resolve the target',
  '',
  'Show the proposal:',
  '',
  FENCE,
  'For <project>:',
  '  [Person] End user',
  FENCE,
  '',
  '## Agent handshake',
  '',
  'A new section that no reader needs.',
  '',
  '## When to use this',
  '',
  '| Trigger | Use it? |',
  '| --- | --- |',
  '| A new project | Yes |',
  '',
  '---',
  '',
  '*Part of [ApexYard](https://github.com/me2resh/apexyard), multi-project SDLC framework for Claude Code.*',
].join('\n');

test('the heading allowlist reads plain heading text', () => {
  assert.equal(plainHeading('Out of scope (v1)'), 'out of scope');
  assert.equal(plainHeading('Output format (one-project view with `--project <name>`)'), 'output format');
  assert.equal(plainHeading('Escape hatch: Structurizr DSL (L3+)'), 'escape hatch');
  for (const h of ['usage', 'options', 'output location', 'when to use this', 'when not to use this skill', 'related skills', 'examples']) {
    assert.ok(SKILL_SECTIONS.some((re) => re.test(h)), h);
  }
  for (const h of ['process', 'rules', 'path resolution', 'anti-patterns', 'notes', 'agent handshake']) {
    assert.ok(!SKILL_SECTIONS.some((re) => re.test(h)), h);
  }
});

test('a skill page keeps the allowlisted sections and fails closed on a new section', () => {
  const out = humanSkill(SKILL, { name: 'sample' }).lines.join('\n');
  assert.match(out, /^Makes a sample report for a project\.$/m);
  assert.match(out, /^## Usage$/m);
  assert.match(out, /^## When to use this$/m);
  assert.match(out, /\/sample my-app/);
  for (const gone of ['## Path resolution', '## Process', '## Agent handshake', 'A new section that no reader needs', 'Read `.claude/rules/x.md`', 'Part of [ApexYard]']) {
    assert.ok(!out.includes(gone), `kept: ${gone}`);
  }
});

test('a kept section loses shell blocks, agent lines, step sub-sections and internal links', () => {
  const out = humanSkill(SKILL, { name: 'sample' }).lines.join('\n');
  assert.ok(!out.includes(`${FENCE}bash`), 'a bash block is kept');
  assert.ok(!out.includes('Writing: read'), 'the writing instruction is kept');
  assert.ok(!out.includes('AskUserQuestion'), 'the agent question line is kept');
  assert.ok(!out.includes('### Step 2'), 'the step sub-section is kept');
  assert.ok(!out.includes('active-issue-skill marker'), 'the marker rule is kept');
  assert.match(out, /See the helper and \[the rule\]\(\.\.\/\.\.\/rules\/x\.md\)\./, 'the helper link is not plain text, or the rule link is lost');
  assert.deepEqual(agentTextProblems(out), []);
});

test('a figure target in a removed section moves to Example output, and the figure still applies', () => {
  const target = { lang: '', contains: 'For <project>:' };
  const out = humanSkill(SKILL, { name: 'sample', targets: [target] }).lines.join('\n');
  assert.match(out, new RegExp(`## ${TEXT.skillExamples}\\n\\n${FENCE}\\nFor <project>:`));
  const fig = { src: 'img/diagrams/x.svg', width: 10, height: 10, alt: 'Alt.', caption: 'Caption.', placement: 'replace', kind: 'text', target };
  const top = { src: 'img/diagrams/top-x.svg', width: 10, height: 10, alt: 'Alt.', caption: 'Caption.', placement: 'top' };
  const body = applyFigures(out, 'reference/skills/sample', [fig, top], '/docs');
  assert.ok(body.includes('<img src="/docs/img/diagrams/x.svg"'));
  assert.ok(body.includes('<img src="/docs/img/diagrams/top-x.svg"'));
});

test('a skill with no human part gets the short page', () => {
  const src = ['# /bare', '', '1. Resolve the PR.', '2. Run the gate.', '', 'Never merge.'].join('\n');
  const r = humanSkill(src, { name: 'bare', argumentHint: '<pr-number>' });
  assert.equal(r.human, false);
  assert.deepEqual(r.lines, ['## Usage', '', FENCE, '/bare <pr-number>', FENCE, '', TEXT.noGuide]);
  assert.deepEqual(humanSkill(src, { name: 'bare' }).lines, [TEXT.noGuide]);
});

const ROLE = [
  '# Role: Sample Engineer',
  '',
  '**Persona name**: Sam',
  '',
  'If activated, the first line of your response is:',
  '',
  FENCE,
  'Activating Sam',
  FENCE,
  '',
  '## Identity',
  '',
  'You are a Sample Engineer.',
  '',
  '## Responsibilities',
  '',
  '- Build samples',
  '',
  '## Capabilities',
  '',
  '### CAN Do',
  '',
  '- Write code',
  '',
  '### CANNOT Do',
  '',
  '- Deploy',
  '',
  '## Handoffs',
  '',
  '| To | What I Deliver |',
  '| --- | --- |',
  '| QA | A testable build |',
  '',
  '## Activation mode',
  '',
  '**On trigger**: the hook spawns the sub-agent.',
].join('\n');

test('a role page keeps what the role does, when it starts and what it hands over', () => {
  const triggers = '| **Sample Engineer** | `roles/engineering/sample.md` | Sample work · **review of samples** |';
  const signals = triggerSignals(triggers, 'roles/engineering/sample.md');
  assert.deepEqual(signals, ['Sample work', '**review of samples**']);
  const out = humanRole(ROLE, { title: 'Sample Engineer', signals, agentCount: 16 }).lines.join('\n');
  assert.match(out, /## Responsibilities\n\n- Build samples\n\n## When it starts\n/);
  assert.match(out, /- Sample work\n- \*\*review of samples\*\*/);
  assert.match(out, /## Handoffs/);
  assert.ok(out.includes(TEXT.roleNote(16)));
  for (const gone of ['Identity', 'You are a', 'CAN Do', 'CANNOT Do', 'Capabilities', 'Activation mode', 'spawns the sub-agent', 'your response']) {
    assert.ok(!out.includes(gone), `kept: ${gone}`);
  }
  assert.deepEqual(agentTextProblems(out), []);
});

test('a moved role keeps only its first paragraph', () => {
  const src = ['# Role: Old Designer (moved)', '', '**Persona name**: Old (retired)', '', 'This role moved to the **UI Designer**.', '', '- Spawn `ui-designer` in place of `ux-designer`.'].join('\n');
  assert.deepEqual(humanRole(src, { title: 'Old Designer (moved)' }).lines, ['This role moved to the **UI Designer**.']);
});

// The regression check: the current pages pass, an injected agent step fails.
const LINK = `<p class="provenance"><a href="https://github.com/me2resh/apexyard/blob/v1/x">${TEXT.sourceLink}</a>: <code>x</code> at v1.</p>`;
const page = (body) => `---\ntitle: "x"\n---\n\n${body}\n\n${LINK}\n`;

test('the check passes a clean page and names each kind of agent text', () => {
  assert.deepEqual(checkPage('reference/skills/clean', page('## Usage\n\n```\n/clean\n```')), []);
  const bad = {
    '```bash\nbash run.sh\n```': 'shell code block',
    '### Step 3: Write the files': 'step heading',
    '## Process': 'process heading',
    '### CAN Do': 'CAN list heading',
    '### CANNOT Do': 'CANNOT list heading',
    'Writing: read docs/skills/shared/writing-rule.md before you write a durable artifact.': 'writing rule instruction',
    'Use AskUserQuestion for the choice.': 'agent question tool',
    'The PreToolUse hook reads it.': 'hook event name',
    'Write the active-issue-skill marker first.': 'marker rule',
    'You are a QA Engineer.': 'prompt to the agent',
    'Never merge.': 'rule for the agent',
  };
  for (const [text, rule] of Object.entries(bad)) {
    const problems = checkPage('reference/skills/c4', page(`## Usage\n\n${text}`));
    assert.ok(problems.some((p) => p.startsWith('reference/skills/c4:') && p.includes(rule) && p.includes(text.split('\n')[0])), `${rule}: ${problems.join(' | ')}`);
  }
  assert.ok(checkPage('reference/skills/x', '---\n---\n\nText.').some((p) => p.includes(TEXT.sourceLink)), 'a page with no source link passes');
});

const synced = path.join(ROOT, 'src/content/docs/reference/skills/c4.md');

test('the check passes the current synced pages and fails on an injected agent step', (t) => {
  if (!fs.existsSync(synced)) return t.skip('no sync output; run npm run sync first');
  const ok = spawnSync(process.execPath, ['scripts/check-human-pages.mjs'], { cwd: ROOT, encoding: 'utf8' });
  assert.equal(ok.status, 0, ok.stderr);
  // A copy of the synced pages, with one agent step added to the c4 Usage section.
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'human-pages-'));
  try {
    for (const g of ['skills', 'roles']) fs.cpSync(path.join(ROOT, 'src/content/docs/reference', g), path.join(tmp, 'src/content/docs/reference', g), { recursive: true });
    const file = path.join(tmp, 'src/content/docs/reference/skills/c4.md');
    const md = fs.readFileSync(file, 'utf8').replace('## Usage\n', '## Usage\n\n### Step 0: Write the active-issue-skill marker\n\n```bash\nbash .claude/hooks/mark.sh\n```\n');
    fs.writeFileSync(file, md);
    const bad = spawnSync(process.execPath, ['scripts/check-human-pages.mjs', '--root', tmp], { cwd: ROOT, encoding: 'utf8' });
    assert.equal(bad.status, 1);
    assert.match(bad.stderr, /FAIL reference\/skills\/c4:\d+: step heading: ### Step 0: Write the active-issue-skill marker/);
    assert.match(bad.stderr, /FAIL reference\/skills\/c4:\d+: shell code block: ```bash/);
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});

test('the c4 page shows the human part, the figures and the source link last', (t) => {
  if (!fs.existsSync(synced)) return t.skip('no sync output; run npm run sync first');
  const md = fs.readFileSync(synced, 'utf8');
  for (const h of ['## Usage', '## Output location', '## When to use this', '## Example output']) assert.ok(md.includes(`\n${h}\n`), h);
  for (const f of ['top-c4', 'c4-discovery', 'c4-context', 'c4-container']) assert.ok(md.includes(`/docs/img/diagrams/${f}.svg`), f);
  assert.ok(!md.includes('## Process') && !md.includes('```bash'));
  assert.match(md.trim().split('\n').pop(), /<a href="https:\/\/github\.com\/me2resh\/apexyard\/blob\/v[^/]+\/\.claude\/skills\/c4\/SKILL\.md">Source file on GitHub<\/a>/);
});

test('the generated page text passes the strict STE100 lint', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'human-text-'));
  try {
    const file = path.join(dir, 'generated.md');
    const lines = [TEXT.noGuide, '', `## ${TEXT.whenStarts}`, '', TEXT.whenStartsLead, '', TEXT.whenStartsPrompt('QA Engineer'), '', TEXT.roleNote(16), '', `## ${TEXT.skillExamples}`, '', `## ${TEXT.roleExamples}`, '', TEXT.sourceLink];
    fs.writeFileSync(file, lines.join('\n') + '\n');
    const r = spawnSync(process.execPath, ['scripts/lint-docs.mjs', '--strict', file], { cwd: ROOT, encoding: 'utf8' });
    assert.equal(r.status, 0, r.stdout);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
