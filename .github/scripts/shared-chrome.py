#!/usr/bin/env python3
"""Write canonical chrome, or --check it without changing files."""
import argparse
import fnmatch
import json
from pathlib import Path
import re

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--check', action='store_true')
parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[2])
args = parser.parse_args()
root = args.root
source = Path(__file__).resolve().parents[1] / 'chrome'
exemptions = json.loads((source / 'exemptions.json').read_text())
failed = []
for page in sorted(root.rglob('*.html')):
    rel = page.relative_to(root).as_posix()
    if any(part.startswith('.') or part == 'node_modules' for part in page.relative_to(root).parts):
        continue
    # OG templates are render inputs, not published pages.
    if rel.startswith('og/templates/'):
        continue
    if any(fnmatch.fnmatch(rel, pattern) for pattern in exemptions):
        continue
    if page.is_symlink() and not args.check:
        continue
    text = page.read_text()
    updated = text
    for part in ('header', 'footer'):
        canonical = (source / (part + '.partial')).read_text().rstrip()
        href = '/' + (rel[:-5] if rel != 'index.html' else '')
        canonical = re.sub(
            r'<a\b[^>]*>',
            lambda m: m[0][:-1] + ' aria-current="page">'
            if re.search(r'\bhref="' + re.escape(href) + r'"', m[0]) else m[0],
            canonical,
        )
        block = f'<!-- BEGIN shared:{part} -->\n{canonical}\n<!-- END shared:{part} -->'
        pattern = rf'<!-- BEGIN shared:{part} -->.*?<!-- END shared:{part} -->'
        matches = list(re.finditer(pattern, updated, re.S))
        tags = re.findall(r'<header class="hdr"' if part == 'header' else r'<footer\b', updated)
        if len(matches) != 1 or len(tags) != 1:
            failed.append(f'{rel}: expected one marked {part}')
            continue
        if matches[0][0] != block:
            if args.check:
                failed.append(f'{rel}: {part} differs from shared source')
            else:
                updated = re.sub(pattern, lambda _: block, updated, flags=re.S)
    if not args.check and updated != text:
        page.write_text(updated)
if failed:
    raise SystemExit('\n'.join(failed))
print('shared-chrome: all pages match' if args.check else 'shared-chrome: pages updated')
