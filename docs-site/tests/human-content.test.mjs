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

// Review of 6bb0c06 (#325): these lines from the status and plan-initiative
// pages are agent instructions. The check must name each one, and the
// current synced pages must not hold them.
const REVIEW_LINES = {
  'reference/skills/status': [
    'When `--briefing` (or `-b`) is passed, skip every other section and shell out to `.claude/skills/status/briefing.sh`. The full default `/status` output is unchanged for invocations without the flag.',
    'Also run it once for the ops repo.',
    'Use the helper from the ops repo, passing the clone directory as its argument:',
    'The helper prints tab-separated fields with a header: `path`, `branch`, `owner`, `work`, and `ticket`.',
    'The helper omits the main working tree.',
    'After exit 0 with only a header, show `Worktrees: none` for that repo.',
    'After exit 2, show `Worktrees: report failed — <stderr>`.',
  ],
  'reference/skills/plan-initiative': [
    'The slug is the only argument. It supplies the filename (`<slug>.md`) and identifies the initiative during the interview. The slug must use kebab-case. If the argument uses another form, convert it to kebab-case and confirm before continuing.',
    'If the operator supplies no slug, ask:',
    'Create either directory on first write if missing.',
  ],
};

test('the check names each agent line that the 6bb0c06 review found', () => {
  for (const [slug, lines] of Object.entries(REVIEW_LINES)) {
    for (const l of lines) {
      const problems = checkPage(slug, page(`## Usage\n\n${l}`));
      assert.ok(problems.some((p) => p.startsWith(`${slug}:4: `)), `${slug}: not found: ${l}`);
    }
  }
});

test('a kept line loses only its agent sentences', () => {
  const out = humanSkill(['# /x', '', '## Usage', '', REVIEW_LINES['reference/skills/plan-initiative'][0], '', 'If the operator supplies no slug, ask:', '', FENCE, 'What is the slug?', FENCE].join('\n'), { name: 'x' }).lines.join('\n');
  assert.match(out, /The slug must use kebab-case\.$/m);
  assert.ok(!out.includes('convert it'), out);
  assert.ok(!out.includes('What is the slug?'), 'the block after a removed "ask:" line stays');
});

test('the status and plan-initiative pages hold none of the review lines', (t) => {
  if (!fs.existsSync(synced)) return t.skip('no sync output; run npm run sync first');
  for (const [slug, lines] of Object.entries(REVIEW_LINES)) {
    const md = fs.readFileSync(path.join(ROOT, `src/content/docs/${slug}.md`), 'utf8');
    assert.deepEqual(checkPage(slug, md), [], slug);
    for (const l of lines) assert.ok(!md.includes(l), `${slug} still shows: ${l}`);
  }
});

test('a reference to removed text goes, and a reference to kept text stays', () => {
  const src = [
    '# /x', '', '## Usage', '',
    '- `/x trend`: the trend report. See § "Trend-only mode" below.',
    'It runs once (step 3 below), then stops.',
    'See "Usage" above for the forms.',
    '', '## Process', '', 'Steps.', '', '## Trend-only mode: `/x trend`', '', 'Agent steps.',
  ].join('\n');
  const out = humanSkill(src, { name: 'x' }).lines.join('\n');
  assert.match(out, /^- `\/x trend`: the trend report\.$/m);
  assert.match(out, /^It runs once, then stops\.$/m);
  assert.match(out, /^See "Usage" above for the forms\.$/m);
  const bad = checkPage('reference/skills/x', page('## Usage\n\nSee § "Trend-only mode" below.'));
  assert.ok(bad.some((p) => p.includes('reference to removed text')), bad.join(' | '));
});

test('reader sections from the review are kept, and generic Modes only where listed', () => {
  const mk = (h, body) => ['# /x', '', `## ${h}`, '', body].join('\n');
  for (const h of ['Briefing mode (`--briefing` / `-b`)', 'Verbose mode', 'Verdict logic', 'Deep-dive companions', 'Subcommands']) {
    assert.ok(humanSkill(mk(h, 'Reader text.'), { name: 'x' }).human, h);
  }
  assert.equal(humanSkill(mk('Modes', 'Reader text.'), { name: 'task' }).human, false);
  assert.equal(humanSkill(mk('Modes', 'Reader text.'), { name: 'split-portfolio' }).human, true);
});

// Rex review 6380352056: the writing-standard instruction wraps across lines
// on /release and /release-sync, so the line rules missed it.
const WRAPPED = [
  '# /rel: Cut a release',
  '',
  'Cuts a release from dev.',
  '',
  'The sync PR body is a durable, human-facing artefact. Read',
  '`.claude/rules/writing-standard.md`. Use the **controlled technical writing profile**: lead with the',
  'outcome and next action, use plain concise prose, and remove empty sections.',
  '',
  '## Usage',
  '',
  'Run it after a release merges. Read',
  '`.claude/rules/writing-standard.md` first.',
  '',
  FENCE,
  '/rel',
  FENCE,
].join('\n');

test('a wrapped writing-standard paragraph goes from the intro and kept sections', () => {
  const out = humanSkill(WRAPPED, { name: 'rel' }).lines.join('\n');
  assert.ok(!/writing-standard|writing profile/i.test(out), out);
  assert.match(out, /Cuts a release from dev\./);
  assert.match(out, /\/rel/);
});

test('the check flags the writing-standard reference', () => {
  const problems = checkPage('reference/skills/rel', page('## Usage\n\nRead\n`.claude/rules/writing-standard.md`. Use the controlled technical writing profile.'));
  assert.ok(problems.some((p) => p.includes('writing standard reference')), problems.join('\n'));
});

test('the release pages hold no writing-standard instruction', (t) => {
  if (!fs.existsSync(synced)) return t.skip('no sync output; run npm run sync first');
  for (const slug of ['reference/skills/release', 'reference/skills/release-sync']) {
    const md = fs.readFileSync(path.join(ROOT, `src/content/docs/${slug}.md`), 'utf8');
    assert.ok(!/writing-standard|writing profile/i.test(md), `${slug} still shows the writing instruction`);
    assert.deepEqual(checkPage(slug, md), [], slug);
  }
});
