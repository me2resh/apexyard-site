// #331: label the cells of the "Pick a skill" tables. A rehype plugin adds a
// data-label attribute to each cell, and the class ay-stack to the table.
// The CSS shows each row as a stacked block at narrow widths. The table
// stays a real table for screen readers.

const HEADER = ['Skill', 'What it gives you', 'When to use it'];

const text = (node) => (node.type === 'text' ? node.value : (node.children || []).map(text).join(''));
const kids = (node, name) => (node.children || []).filter((c) => c.type === 'element' && c.tagName === name);

function find(node, name, out = []) {
  if (node.type === 'element' && node.tagName === name) out.push(node);
  for (const c of node.children || []) find(c, name, out);
  return out;
}

// Label one table in the tree. Returns true when the table matched.
export function labelTable(table) {
  const head = find(table, 'th').map((th) => text(th).trim());
  if (head.length !== HEADER.length || head.some((h, i) => h !== HEADER[i])) return false;
  const body = find(table, 'tbody')[0];
  for (const tr of body ? kids(body, 'tr') : []) {
    kids(tr, 'td').forEach((td, i) => {
      td.properties = { ...(td.properties || {}), dataLabel: HEADER[i] };
    });
  }
  const cls = table.properties?.className || [];
  table.properties = { ...(table.properties || {}), className: [...cls, 'ay-stack'] };
  return true;
}

export default function rehypeTableLabels() {
  return (tree) => {
    for (const table of find(tree, 'table')) labelTable(table);
  };
}
