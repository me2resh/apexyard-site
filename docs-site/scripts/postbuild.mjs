#!/usr/bin/env node
// Clean the built HTML.
// build.format 'file' makes Astro write links as /docs/a/b.html. The site
// serves /docs/a/b, so this step removes the .html suffix from docs links,
// the canonical URL and og:url. The 404 route of Starlight is not used.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const DIST = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'dist');

function* htmlFiles(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) yield* htmlFiles(p);
    else if (e.name.endsWith('.html')) yield p;
  }
}

// Preload the latin subsets of the title font and the text font. The page
// title is the largest element, so this shortens the largest paint.
const fonts = fs
  .readdirSync(path.join(DIST, '_astro'))
  .filter((f) => /^(archivo-latin-wdth-normal|ibm-plex-sans-latin-400-normal)\..*\.woff2$/.test(f));
const preload = fonts.map((f) => `<link rel="preload" href="/docs/_astro/${f}" as="font" type="font/woff2" crossorigin>`).join('');

// #238 (G10): each page with a Markdown copy at the same path names that copy
// in its head, so an agent finds the low-token version from the HTML page.
function alternate(file) {
  const md = file.replace(/\.html$/, '.md');
  if (!fs.existsSync(md)) return '';
  const href = '/docs/' + path.relative(DIST, md).split(path.sep).join('/');
  return `<link rel="alternate" type="text/markdown" href="${href}">`;
}

let n = 0;
for (const file of htmlFiles(DIST)) {
  const before = fs.readFileSync(file, 'utf8');
  const after = before
    .replace('<meta charset="utf-8"/>', `<meta charset="utf-8"/>${preload}${alternate(file)}`)
    .replace(/((?:href|content)=")((?:https:\/\/apexyard\.ai)?\/docs\/[^"#?]*?)(?:\/index)?\.html(?=["#?])/g, '$1$2')
    .replace(/((?:href|content)=")(https:\/\/apexyard\.ai)?\/docs\/index(?=["#?])/g, '$1$2/docs');
  if (after !== before) {
    fs.writeFileSync(file, after);
    n++;
  }
}
fs.rmSync(path.join(DIST, '404.html'), { force: true });
console.log(`postbuild: cleaned links in ${n} files`);

// #252: every built /docs page is in dist/sitemap.xml. Starlight may also
// write sitemap-index.xml. Clean those locs to the extensionless URLs the
// site serves, then write the list this build actually produced.
function cleanLoc(loc) {
  if (/\.xml(?:$|[#?])/.test(loc)) return loc;
  let u = loc.replace(/\/index\.html(?=$|[#?])/, '').replace(/\.html(?=$|[#?])/, '');
  u = u.replace(/\/index(?=$|[#?])/, '');
  if (u.length > 'https://apexyard.ai'.length && u.endsWith('/')) u = u.slice(0, -1);
  return u;
}

for (const name of fs.readdirSync(DIST)) {
  if (!/^sitemap.*\.xml$/.test(name)) continue;
  const file = path.join(DIST, name);
  const before = fs.readFileSync(file, 'utf8');
  const after = before.replace(/<loc>([^<]+)<\/loc>/g, (_, loc) => `<loc>${cleanLoc(loc)}</loc>`);
  if (after !== before) fs.writeFileSync(file, after);
}

const pages = [];
for (const file of htmlFiles(DIST)) {
  const rel = path.relative(DIST, file).split(path.sep).join('/');
  if (rel.startsWith('pagefind/') || rel.startsWith('_astro/') || rel === '404.html') continue;
  const route = rel === 'index.html' ? '' : rel.replace(/\.html$/, '');
  pages.push(`https://apexyard.ai/docs${route ? `/${route}` : ''}`);
}
pages.sort();
const sitemap = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${pages.map((u) => `  <url><loc>${u}</loc></url>`).join('\n')}
</urlset>
`;
fs.writeFileSync(path.join(DIST, 'sitemap.xml'), sitemap);
console.log(`postbuild: sitemap.xml lists ${pages.length} docs pages`);
