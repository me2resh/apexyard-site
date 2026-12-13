// #307: the "All skills" check reads only the table links.
// The sidebar on the same page links every skill, so a check that reads the
// whole page could never fail. These tests need no build.
import test from 'node:test';
import assert from 'node:assert/strict';
import { overviewProblems, tableLinks } from '../scripts/skills-overview-check.mjs';

const slugs = ['reference/skills/c4', 'reference/skills/feature'];
const sidebar = '<nav><ul>' + slugs.map((s) => `<li><a href="/docs/${s}">x</a></li>`).join('') + '</ul></nav>';
const table = (rows) => `<table><thead><tr><th>Skill</th></tr></thead><tbody>${rows.map((s) => `<tr><td><a href="/docs/${s}"><code>x</code></a></td></tr>`).join('')}</tbody></table>`;

test('an empty overview table fails, even when the sidebar links every skill', () => {
  const problems = overviewProblems(sidebar + table([]), slugs);
  assert.equal(problems.length, 2);
});

test('a table that leaves out one skill fails for that skill only', () => {
  const problems = overviewProblems(sidebar + table([slugs[0]]), slugs);
  assert.deepEqual(problems, ['the overview table does not link reference/skills/feature.']);
});

test('a table that links every skill passes', () => {
  assert.deepEqual(overviewProblems(sidebar + table(slugs), slugs), []);
});

test('links outside a table do not count', () => {
  assert.equal(tableLinks(sidebar).size, 0);
});
