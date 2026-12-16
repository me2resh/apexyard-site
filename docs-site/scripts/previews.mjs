// Document previews (#318, AgDR-0025). A preview shows a filled sample of a
// file that a skill or a role writes, as page HTML in a framed card.
//
// The sample is a markdown file in samples/previews/ (or an HTML fragment
// that scripts/diagrams.mjs writes from a real renderer). This module renders
// it to HTML with the markdown processor that the docs build uses, then:
//   - changes each heading into a styled paragraph, so the card adds no entry
//     to the page table of contents and no duplicate anchor;
//   - changes each link into plain styled text, because the sample links
//     point to sample files that do not exist;
//   - puts the matching diagram image in place of each Mermaid block;
//   - writes the card on one line, so the page markdown keeps it as one
//     HTML block.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createMarkdownProcessor } from '@astrojs/markdown-remark';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
export const PREVIEW_CLASS = 'doc-preview';

const attr = (s) => String(s).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

let processor = null;
async function markdownToHtml(md) {
  // No smart punctuation: "--" must stay "--", and no syntax colours.
  if (!processor) processor = await createMarkdownProcessor({ syntaxHighlight: false, smartypants: false });
  return (await processor.render(md)).code;
}

// Change rendered HTML into card-safe HTML. Exported for the test.
export function cardBody(html, f, base) {
  const diagrams = f.diagrams || [];
  let i = 0;
  const out = html
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/<h([1-6])(?:\s[^>]*)?>([\s\S]*?)<\/h\1>/g, '<p class="doc-h doc-h$1">$2</p>')
    .replace(/<a\s[^>]*>([\s\S]*?)<\/a>/g, '<span class="doc-link">$1</span>')
    .replace(/<pre><code class="language-mermaid">[\s\S]*?<\/code><\/pre>/g, () => {
      const name = diagrams[i];
      const alt = (f.diagramAlt || [])[i] || 'Diagram from the sample file.';
      i++;
      if (!name) throw new Error(`Preview ${f.sample}: a Mermaid block has no image. Add it to "diagrams".`);
      const src = `${base}/img/diagrams/${name}.svg`;
      // The intrinsic size stops a layout shift while the lazy image loads.
      const svgFile = fileURLToPath(new URL(`../public/img/diagrams/${name}.svg`, import.meta.url));
      const head = fs.existsSync(svgFile) ? fs.readFileSync(svgFile, 'utf8').slice(0, 600) : '';
      const w = (head.match(/<svg[^>]*\swidth="(\d+)"/) || [])[1];
      const h = (head.match(/<svg[^>]*\sheight="(\d+)"/) || [])[1];
      const size = w && h ? ` width="${w}" height="${h}"` : '';
      return `<p class="doc-diagram"><a href="${src}"><img src="${src}" alt="${attr(alt)}"${size} loading="lazy" decoding="async"></a></p>`;
    })
    .replace(/<pre>([\s\S]*?)<\/pre>/g, (m, inner) => `<pre>${inner.replace(/\n/g, '&#10;')}</pre>`)
    // A line break in a paragraph stays a line break, as in a tracker issue.
    .replace(/<p>([\s\S]*?)<\/p>/g, (m, inner) => `<p>${inner.replace(/<br>\n/g, '<br>').replace(/\n/g, '<br>')}</p>`)
    .replace(/\n+/g, ' ');
  if (i !== diagrams.length) throw new Error(`Preview ${f.sample}: ${diagrams.length} images for ${i} Mermaid blocks.`);
  return out.trim();
}

export function cardHtml(f, body) {
  return `<section class="${PREVIEW_CLASS}" aria-label="${attr(f.tag || 'Sample file')}: ${attr(f.file)}">` +
    `<p class="doc-path"><span class="doc-tag">${attr(f.tag || 'Sample file')}</span> <code>${attr(f.file)}</code></p>` +
    `<div class="doc-body">${body}</div>` +
    `<p class="doc-note">${attr(f.caption)}</p></section>`;
}

// Read and render one preview entry. Returns the one-line card HTML.
export async function renderPreview(f, base) {
  const file = path.join(ROOT, f.sample);
  if (!fs.existsSync(file)) throw new Error(`Preview sample ${f.sample} does not exist.`);
  const text = fs.readFileSync(file, 'utf8');
  const html = f.sample.endsWith('.html') ? text : await markdownToHtml(text);
  return cardHtml(f, cardBody(html, f, base));
}

// Add the rendered card to each preview entry of a page.
export async function withPreviews(figs, base) {
  return Promise.all(figs.map(async (f) => (f.placement === 'preview' ? { ...f, html: await renderPreview(f, base) } : f)));
}
