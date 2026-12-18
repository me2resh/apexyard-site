// #327: the job map of the Skills section. These tests need no build.
import test from 'node:test';
import assert from 'node:assert/strict';
import { groupByJob, jobTables, jobLinkProblems } from '../scripts/skill-jobs.mjs';
import { SKILL_JOBS, OTHER_SKILLS } from '../content-map.mjs';

const page = (name) => ({ slug: `reference/skills/${name}`, title: `/${name}`, description: `The ${name} skill.` });
const jobs = [
  { id: 'job-plan', title: 'Plan', summary: 'Plan the work.', skills: [['idea', 'An idea.', 'You have an idea.']] },
  { id: 'job-build', title: 'Build', summary: 'Build it.', skills: [['debug', 'A debug process.', 'A bug stays.']] },
];

test('each mapped skill goes into its job, with a link to the Reference page', () => {
  const { groups, warnings, errors } = groupByJob([page('idea'), page('debug')], jobs, OTHER_SKILLS);
  assert.deepEqual(errors, []);
  assert.deepEqual(warnings, []);
  assert.deepEqual(groups.map((g) => [g.id, g.links.map((l) => l.slug)]), [
    ['job-plan', ['reference/skills/idea']],
    ['job-build', ['reference/skills/debug']],
  ]);
});

test('a skill with no job goes into Other skills, with a warning and no error', () => {
  const { groups, warnings, errors } = groupByJob([page('idea'), page('debug'), page('new-skill')], jobs, OTHER_SKILLS);
  assert.deepEqual(errors, []);
  assert.equal(warnings.length, 1);
  assert.match(warnings[0], /new-skill has no job, so it goes into "Other skills"/);
  const other = groups.find((g) => g.id === OTHER_SKILLS.id);
  assert.deepEqual(other.links.map((l) => l.slug), ['reference/skills/new-skill']);
});

test('the Other skills group is left out when each skill has a job', () => {
  const { groups } = groupByJob([page('idea'), page('debug')], jobs, OTHER_SKILLS);
  assert.equal(groups.some((g) => g.id === OTHER_SKILLS.id), false);
});

test('a skill in two jobs is an error', () => {
  const twice = [jobs[0], { ...jobs[1], skills: [['idea', 'x', 'y']] }];
  const { errors } = groupByJob([page('idea')], twice, OTHER_SKILLS);
  assert.equal(errors.length, 1);
  assert.match(errors[0], /idea in Plan and in Build/);
});

test('a mapped skill that the tag does not have gives a warning', () => {
  const { warnings } = groupByJob([page('idea')], jobs, OTHER_SKILLS, ['idea']);
  assert.equal(warnings.length, 1);
  assert.match(warnings[0], /lists debug in Build, but the tag has no such skill/);
});

test('a mapped skill that the deny filter removed gives no warning and no link', () => {
  const { groups, warnings } = groupByJob([page('idea')], jobs, OTHER_SKILLS, ['idea', 'debug']);
  assert.deepEqual(warnings, []);
  assert.equal(groups.some((g) => g.id === 'job-build'), false);
});

test('the job tables have one heading and one row for each skill', () => {
  const { groups } = groupByJob([page('idea'), page('debug')], jobs, OTHER_SKILLS);
  const md = jobTables(groups).join('\n');
  assert.match(md, /^## Plan$/m);
  assert.match(md, /^\| Skill \| What it gives you \| When to use it \|$/m);
  assert.match(md, /^\| \[`\/idea`\]\(\/docs\/reference\/skills\/idea\) \| An idea\. \| You have an idea\. \|$/m);
});

test('the link check finds a missing skill, a skill in two groups and a link to a page that is not a skill', () => {
  const slugs = ['reference/skills/a', 'reference/skills/b', 'reference/skills/c'];
  const groups = [
    { title: 'Plan', links: [{ slug: 'reference/skills/a' }, { slug: 'reference/hooks/overview' }] },
    { title: 'Build', links: [{ slug: 'reference/skills/a' }, { slug: 'reference/skills/b' }] },
  ];
  assert.deepEqual(jobLinkProblems(slugs, groups), [
    'the Plan group links reference/hooks/overview, which is not a skill page.',
    '2 job groups link reference/skills/a. Each skill must be in one job.',
    'no job group links reference/skills/c.',
  ]);
});

test('the job map in content-map.mjs has the seven jobs in order, and no skill in two jobs', () => {
  assert.deepEqual(SKILL_JOBS.map((j) => j.title), ['Plan', 'Design', 'Build', 'Review', 'Audit', 'Ship', 'Portfolio and status']);
  const names = SKILL_JOBS.flatMap((j) => j.skills.map(([name]) => name));
  assert.equal(new Set(names).size, names.length);
  for (const j of SKILL_JOBS) for (const entry of j.skills) assert.equal(entry.length, 3, `${entry[0]} needs a name, what it gives you and when to use it`);
});

// #331: the skill breadcrumb and the stacked table.
import { skillJob, crumbProblems, stackProblems } from '../scripts/skill-jobs.mjs';
import { labelTable } from '../scripts/table-labels.mjs';

const navSample = { sections: [{ groups: [{ job: true, title: 'Design', links: [{ slug: 'reference/skills/feature-diagram' }] }, { title: 'Skills A to Z', pages: [] }] }] };
const crumbHtml = (items) => `<nav class="ay-crumbs" aria-label="Breadcrumb"><ol>${items.map((i) => `<li><a href="/x">${i}</a></li>`).join('')}</ol></nav>`;

test('skillJob finds the job of a skill page', () => {
  assert.deepEqual(skillJob(navSample, 'reference/skills/feature-diagram', (t) => t.toLowerCase()), { job: 'Design', anchor: 'design' });
  assert.equal(skillJob(navSample, 'quickstart/install', (t) => t), null);
});

test('a skill breadcrumb with Reference fails', () => {
  const html = crumbHtml(['Docs', 'Reference', 'Skills A to Z', '/feature-diagram']);
  assert.equal(crumbProblems(html, 'reference/skills/feature-diagram', 'Design', '/feature-diagram').length, 1);
});

test('a skill breadcrumb with the job passes', () => {
  const html = crumbHtml(['Docs', 'Skills', 'Design', '/feature-diagram']);
  assert.deepEqual(crumbProblems(html, 'reference/skills/feature-diagram', 'Design', '/feature-diagram'), []);
});

const el = (tagName, children = [], properties = {}) => ({ type: 'element', tagName, properties, children });
const txt = (value) => ({ type: 'text', value });

test('labelTable labels the cells of a Pick a skill table only', () => {
  const mk = (heads) => el('table', [el('thead', [el('tr', heads.map((h) => el('th', [txt(h)])))]), el('tbody', [el('tr', [el('td'), el('td'), el('td')])])]);
  const t = mk(['Skill', 'What it gives you', 'When to use it']);
  assert.equal(labelTable(t), true);
  assert.equal(t.children[1].children[0].children[1].properties.dataLabel, 'What it gives you');
  assert.equal(labelTable(mk(['A', 'B', 'C'])), false);
});

test('stackProblems fails an unlabeled table and passes a labeled one', () => {
  const row = '<tr><td data-label="Skill">a</td><td data-label="What it gives you">b</td><td data-label="When to use it">c</td></tr>';
  assert.deepEqual(stackProblems(`<table class="ay-stack"><tbody>${row}</tbody></table>`), []);
  assert.ok(stackProblems('<table><tbody><tr><td>a</td><td>b</td><td>c</td></tr></tbody></table>').length > 0);
});
