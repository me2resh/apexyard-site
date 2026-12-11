// The "What ApexYard is" page must open with the README intro.
// From v6.1.0 the README puts its intro above the first heading, so a
// section part cannot read it. The page keeps the intro in a text part.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { SECTIONS } from '../content-map.mjs';

const SLUG = 'quickstart/what-is-apexyard';
const INTRO = "ApexYard gives your agents a team's process";

function findPage(node) {
  if (Array.isArray(node)) {
    for (const item of node) {
      const hit = findPage(item);
      if (hit) return hit;
    }
  } else if (node && typeof node === 'object') {
    if (node.slug === SLUG) return node;
    for (const value of Object.values(node)) {
      const hit = findPage(value);
      if (hit) return hit;
    }
  }
  return null;
}

test('the content map gives the page an intro before the README sections', () => {
  const page = findPage(SECTIONS);
  assert.ok(page, `no page with slug ${SLUG}`);
  const [first] = page.parts;
  assert.equal(typeof first.text, 'string', 'the first part must be a text part');
  assert.ok(first.text.startsWith(INTRO), 'the text part must start with the README intro');
});

test('the built page starts with the intro when the build output exists', (t) => {
  const built = new URL(`../src/content/docs/${SLUG}.md`, import.meta.url);
  if (!fs.existsSync(built)) {
    t.skip('no build output; run the build first');
    return;
  }
  const body = fs.readFileSync(built, 'utf8').replace(/^---\n[\s\S]*?\n---\n/, '').trimStart();
  assert.ok(body.startsWith(INTRO), 'the page body must start with the README intro');
});
