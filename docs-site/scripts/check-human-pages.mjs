#!/usr/bin/env node
// Check that no agent text is back on a skill or role page (#319).
//
// Reads each synced page under src/content/docs/reference/skills/ and
// src/content/docs/reference/roles/. Fails when a page holds a shell code
// block, an agent procedure heading, a CAN or CANNOT list, or an
// instruction line to the agent. scripts/human-content.mjs holds the rules.
// Each page must end with the "Source file on GitHub" link.
//
// Usage: node scripts/check-human-pages.mjs [--root DIR]
// Exit 0 when all pages pass. Exit 1 and list each problem otherwise.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { agentTextProblems, TEXT } from './human-content.mjs';
import { HOW_IT_WORKS } from '../content-map.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const at = process.argv.indexOf('--root');
const ROOT = at > 0 ? path.resolve(process.argv[at + 1]) : path.resolve(HERE, '..');
const DOCS = path.join(ROOT, 'src', 'content', 'docs');
const GROUPS = ['reference/skills', 'reference/roles'];
// Pages in these folders that the human-content filter does not build.
const SKIP = new Set(['reference/skills/overview']);

// #335: a skill in content-map.mjs HOW_IT_WORKS must show its block: the
// heading, the paragraph and the diagram with its alt text.
export function howItWorksProblems(slug, body, map = HOW_IT_WORKS) {
  const name = slug.startsWith('reference/skills/') ? slug.slice('reference/skills/'.length) : null;
  const h = name && Object.hasOwn(map, name) ? map[name] : null;
  if (!h) return [];
  const out = [];
  const lines = body.split('\n');
  const at = lines.indexOf(`## ${TEXT.howItWorks}`);
  if (body.includes(TEXT.noGuide)) out.push(`${slug}: the page shows the "no reader guide" note`);
  if (at < 0) return [...out, `${slug}: the "${TEXT.howItWorks}" block is missing`];
  const first = lines.findIndex((l) => /^##\s/.test(l));
  if (first !== at) out.push(`${slug}: the "${TEXT.howItWorks}" block is not the first section`);
  const next = lines.findIndex((l, i) => i > at && /^##\s/.test(l));
  const block = lines.slice(at + 1, next < 0 ? lines.length : next).join('\n');
  if (!block.includes(h.text)) out.push(`${slug}: the "${TEXT.howItWorks}" paragraph is missing`);
  const img = block.match(new RegExp(`<img src="[^"]*/${h.figure.src.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}" alt="([^"]*)"`));
  if (!img) out.push(`${slug}: the "${TEXT.howItWorks}" diagram ${h.figure.src} is missing`);
  else if (!img[1].trim()) out.push(`${slug}: the "${TEXT.howItWorks}" diagram has no alt text`);
  return out;
}

export function checkPage(slug, text) {
  const body = text.replace(/^---\n[\s\S]*?\n---\n/, '');
  const out = agentTextProblems(body).map((p) => `${slug}:${p.line}: ${p.rule}: ${p.text.slice(0, 120)}`);
  out.push(...howItWorksProblems(slug, body));
  const last = body.trim().split('\n').pop() || '';
  if (!last.includes(`>${TEXT.sourceLink}</a>`)) out.push(`${slug}: the page does not end with the "${TEXT.sourceLink}" link`);
  return out;
}

function main() {
  const problems = [];
  let pages = 0;
  for (const g of GROUPS) {
    const dir = path.join(DOCS, g);
    if (!fs.existsSync(dir)) {
      console.error(`check-human-pages: ${dir} is missing. Run "npm run sync" first.`);
      process.exit(1);
    }
    for (const f of fs.readdirSync(dir).filter((x) => x.endsWith('.md')).sort()) {
      const slug = `${g}/${f.replace(/\.md$/, '')}`;
      if (SKIP.has(slug)) continue;
      pages++;
      problems.push(...checkPage(slug, fs.readFileSync(path.join(dir, f), 'utf8')));
    }
  }
  // #335: each HOW_IT_WORKS skill must have a page.
  for (const name of Object.keys(HOW_IT_WORKS)) {
    if (!fs.existsSync(path.join(DOCS, 'reference/skills', `${name}.md`))) problems.push(`reference/skills/${name}: the page is missing, so its "${TEXT.howItWorks}" block is missing`);
  }
  console.log(`check-human-pages: ${pages} skill and role pages`);
  if (problems.length) {
    for (const p of problems) console.error(`FAIL ${p}`);
    console.error(`check-human-pages: ${problems.length} problems`);
    process.exit(1);
  }
  console.log('check-human-pages: no agent text on any page');
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
