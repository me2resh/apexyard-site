// #226: the docs header lockup holds two links. The mark and the name go to
// the site home, and the section label goes to the docs home.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const header = fs.readFileSync(new URL('../src/components/Header.astro', import.meta.url), 'utf8');

test('the mark and the name link to the site home', () => {
  assert.match(
    header,
    /<a href="\/" class="ay-brand__home" aria-label="ApexYard home">\s*<Mark \/>\s*<span class="ay-brand__name">ApexYard<\/span>\s*<\/a>/,
  );
});

test('the section label links to the docs home', () => {
  assert.match(header, /<a href="\/docs" class="ay-brand__section" aria-label="Docs home">Docs<\/a>/);
});

test('no single link wraps the whole lockup', () => {
  assert.doesNotMatch(header, /<a href="\/docs" class="ay-brand">/);
});
