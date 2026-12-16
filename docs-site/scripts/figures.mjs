// Diagram figures (#318, AgDR-0025). Put rendered SVG images on a docs page.
//
// content-map.mjs FIGURES lists the images, keyed by page slug. Each entry
// has a placement:
//
//   top      The overview image for the page. It goes before the first
//            heading. When the page starts with a text paragraph, it goes
//            directly after that paragraph.
//   replace  The image replaces one fenced block (a diagram source, a
//            text-art block or a text output that describes a diagram).
//            The raw block moves into a closed <details> block under the
//            image. The summary is "Source" for diagram code (kind: source)
//            and "Text version" for text-art and text output (kind: text).
//   above    The image goes directly above one fenced block, and the block
//            stays open. Use it when the block is reference text that the
//            reader needs, for example an input format, and the image shows
//            what a tool makes from a filled sample of it.
//   preview  A framed document card replaces one fenced block that is a
//            template of a file. The card shows a filled sample of that
//            file as page HTML (scripts/previews.mjs renders it before this
//            step and sets f.html). The template moves into a closed
//            "Source" details block under the card.
//
// A replace, above or preview target finds the block by language and text. When a target is
// not found, or matches more than one block, applyFigures throws. The sync
// then fails, so a framework text change cannot silently drop an image.

const OPEN = /^(\s{0,3})(`{3,}|~{3,})\s*([^\s`]*)/;
export const DETAILS_OPEN = '<details class="diagram-text">';
export const SUMMARY = { source: 'Source', text: 'Text version' };
export const detailsLine = (kind) => `${DETAILS_OPEN}<summary>${SUMMARY[kind]}</summary>`;

const attr = (s) => String(s).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

export function figureHtml(base, f) {
  // The link opens the SVG at full size: the page column shows it scaled down.
  const cls = f.placement === 'top' ? 'shot diagram diagram-top' : 'shot diagram';
  const lazy = f.placement === 'top' ? '' : ' loading="lazy"';
  return `<figure class="${cls}"><a href="${base}/${f.src}"><img src="${base}/${f.src}" alt="${attr(f.alt)}" width="${f.width}" height="${f.height}"${lazy} decoding="async"></a><figcaption>${attr(f.caption)}</figcaption></figure>`;
}

// Fenced blocks with their line range. A block that a figure already moved
// into a details block does not count as a target again.
export function fencedBlocks(lines) {
  const out = [];
  for (let i = 0; i < lines.length; i++) {
    const m = lines[i].match(OPEN);
    if (!m) continue;
    const fence = m[2];
    let j = i + 1;
    const close = new RegExp(`^\\s{0,3}${fence[0] === '`' ? '`' : '~'}{${fence.length},}\\s*$`);
    while (j < lines.length && !close.test(lines[j])) j++;
    let k = i - 1;
    while (k >= 0 && !lines[k].trim()) k--;
    const moved = k >= 0 && lines[k].trim().startsWith(DETAILS_OPEN);
    out.push({ start: i, end: Math.min(j, lines.length - 1), indent: m[1], lang: m[3] || '', text: lines.slice(i + 1, j).join('\n'), moved });
    i = j;
  }
  return out;
}

export function matchBlocks(lines, target) {
  return fencedBlocks(lines).filter(
    (b) =>
      !b.moved &&
      (target.lang === undefined || b.lang === target.lang) &&
      (target.contains === undefined || b.text.includes(target.contains)),
  );
}

function oneTarget(hits, slug, f, what) {
  if (hits.length !== 1) throw new Error(`Figure ${f.src} on ${slug}: expected one ${what}, found ${hits.length}. Update FIGURES in content-map.mjs.`);
  return hits[0];
}

// Index where the overview goes: before the first heading, or after the
// first paragraph when the page starts with plain text.
export function topIndex(lines) {
  let i = 0;
  while (i < lines.length && !lines[i].trim()) i++;
  if (i >= lines.length) return -1;
  const first = lines[i];
  if (/^#{1,6}\s/.test(first) || OPEN.test(first) || /^\s*[<|]/.test(first)) return i;
  let j = i;
  while (j < lines.length && lines[j].trim() && !/^#{1,6}\s/.test(lines[j]) && !OPEN.test(lines[j])) j++;
  return j;
}

export function applyFigure(body, slug, f, base) {
  const lines = body.split('\n');
  const html = figureHtml(base, f);
  if (f.placement === 'top') {
    const at = topIndex(lines);
    if (at < 0) throw new Error(`Figure ${f.src} on ${slug}: the page body is empty, so the overview has no place.`);
    lines.splice(at, 0, '', html, '');
    return lines.join('\n');
  }
  if (f.placement === 'above') {
    const t = f.target || {};
    if (t.contains === undefined) throw new Error(`Figure ${f.src} on ${slug}: above needs target.contains.`);
    const b = oneTarget(matchBlocks(lines, t), slug, f, `block (${JSON.stringify(t)})`);
    lines.splice(b.start, 0, b.indent + html, '');
    return lines.join('\n');
  }
  if (f.placement === 'preview') {
    const t = f.target || {};
    if (t.contains === undefined) throw new Error(`Preview ${f.sample} on ${slug}: preview needs target.contains.`);
    if (!f.html) throw new Error(`Preview ${f.sample} on ${slug}: the card is not rendered. Call withPreviews first.`);
    const b = oneTarget(matchBlocks(lines, t), slug, { src: f.sample }, `block (${JSON.stringify(t)})`);
    const block = lines.slice(b.start, b.end + 1);
    lines.splice(b.start, b.end - b.start + 1, b.indent + f.html, '', b.indent + detailsLine('source'), '', ...block, '', b.indent + '</details>');
    return lines.join('\n');
  }
  if (f.placement === 'replace') {
    const t = f.target || {};
    if (t.contains === undefined) throw new Error(`Figure ${f.src} on ${slug}: replace needs target.contains.`);
    if (!SUMMARY[f.kind]) throw new Error(`Figure ${f.src} on ${slug}: kind must be "source" or "text".`);
    const b = oneTarget(matchBlocks(lines, t), slug, f, `block (${JSON.stringify(t)})`);
    const block = lines.slice(b.start, b.end + 1);
    const repl = [b.indent + html, '', b.indent + detailsLine(f.kind), '', ...block, '', b.indent + '</details>'];
    lines.splice(b.start, b.end - b.start + 1, ...repl);
    return lines.join('\n');
  }
  throw new Error(`Figure ${f.src} on ${slug}: unknown placement "${f.placement}".`);
}

export function applyFigures(body, slug, figures, base) {
  // Replace the blocks first, then add the overview, so the overview never
  // shifts a block target.
  const order = [...figures.filter((f) => f.placement !== 'top'), ...figures.filter((f) => f.placement === 'top')];
  return order.reduce((acc, f) => applyFigure(acc, slug, f, base), body);
}
