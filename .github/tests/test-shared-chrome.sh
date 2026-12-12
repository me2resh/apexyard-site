#!/usr/bin/env bash
# Canonical markup check plus a mutation proving drift names the page.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
python3 "$root/.github/scripts/shared-chrome.py" --check
python3 - "$root" <<'PYTEST'
from pathlib import Path
import re
import sys
root = Path(sys.argv[1])
header = (root / '.github/chrome/header.partial').read_text()
footer = (root / '.github/chrome/footer.partial').read_text()
nav = re.search(r'<nav.*?</nav>', header, re.S)[0]
assert re.findall(r'<a[^>]*>(.*?)</a>', nav) == ['Build', 'Gate', 'Readiness', 'Pricing', 'Delivery phases', 'Docs', 'Log in']
assert re.findall(r'<h2[^>]*>(.*?)</h2>', footer) == ['Product', 'How it compares', 'Learn', 'Open standards']
for page in root.glob('vs-*.html'):
    line = re.search(r'<p class="wrap also-compare">(.*?)</p>', page.read_text())[1]
    assert line.startswith('Also compare:')
    assert set(re.findall(r'href="([^"]+)"', line)) == {'/' + p.stem for p in root.glob('vs-*.html') if p != page}, page.name
urls = set(re.findall(r'href="([^"]+)"', nav + footer))
urls.discard('/')
# The legal author link is outside the navigation lists.
urls.discard('https://me2resh.com')
for name in ('index.md.gen', 'llms.txt', 'llms-full.txt'):
    section = (root / name).read_text().split('## Shared site navigation', 1)[1]
    links = set(re.findall(r'\]\(([^)]+)\)', section))
    expected = {('https://apexyard.ai' + u if u.startswith('/') else u) for u in urls}
    assert expected == links, (name, expected ^ links)
print('shared-chrome: menu order, footer groups, comparison and discovery links match')
PYTEST
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# Use only public inputs: no local session files enter the feature fixture.
mkdir "$scratch/source"
cp "$root"/*.html "$root/llms.txt" "$root/llms-full.txt" "$root/index.md.gen" "$scratch/source/"
"$root/.github/scripts/apply-features.sh" "$scratch/source" "$scratch/production" build
python3 - "$root" "$scratch/production" <<'PYREGRESSION'
from pathlib import Path
from html.parser import HTMLParser
import re
import sys
root, production = map(Path, sys.argv[1:])
errors = []
class Links(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
    def handle_starttag(self, tag, attrs):
        if tag == 'a':
            self.links.append(dict(attrs))
for page in root.glob('*.html'):
    text = page.read_text()
    href = '/' if page.stem == 'index' else '/' + page.stem
    for part in ('header', 'footer'):
        block = re.search(r'<!-- BEGIN shared:' + part + r' -->(.*?)<!-- END shared:' + part + r' -->', text, re.S)
        if not block:
            continue
        parser = Links()
        parser.feed(block[1])
        for link in parser.links:
            if (link.get('aria-current') == 'page') != (link.get('href') == href):
                errors.append(f'active-page: {page.name} {part} {link.get("href")}')
for page in production.glob('*.html'):
    text = page.read_text()
    block = re.search(r'<!-- BEGIN shared:footer -->(.*?)<!-- END shared:footer -->', text, re.S)
    if block and (re.search(r'<h2[^>]*>Product</h2>', block[1]) or re.search(r'<li\b[^>]*>\s*</li>', block[1])):
        errors.append(f'production-footer: {page.name} has Product heading or empty li')
for name in ('llms.txt', 'llms-full.txt', 'index.md.gen'):
    if re.search(r'^- Product:', (production / name).read_text(), re.M):
        errors.append(f'production-discovery: {name} has Product line')
if errors:
    raise SystemExit('\n'.join(errors))
print('shared-chrome: active-page links and build-only footer/discovery pass')
PYREGRESSION
cp "$root/index.html" "$scratch/index.html"
python3 - "$scratch/index.html" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
p.write_text(p.read_text().replace('How it compares</h2>', 'Drift</h2>'))
PY
if python3 "$root/.github/scripts/shared-chrome.py" --check --root "$scratch" > "$scratch/result" 2>&1; then
  echo 'FAIL: footer drift passes'; exit 1
fi
grep -q 'index.html: footer differs' "$scratch/result"
echo 'shared-chrome: drift fails and names index.html'

mkdir "$scratch/blog"
cp "$root/index.html" "$scratch/blog/post.html"
if python3 "$root/.github/scripts/shared-chrome.py" --check --root "$scratch" > "$scratch/nested-result" 2>&1; then
  echo 'FAIL: nested page drift passes'; exit 1
fi
grep -q 'blog/post.html: .* differs' "$scratch/nested-result"
# Write mode must never modify the target of a symlinked page.
mkdir "$scratch/links"
cp "$scratch/index.html" "$scratch/target"
ln -s "$scratch/target" "$scratch/links/index.html"
python3 "$root/.github/scripts/shared-chrome.py" --root "$scratch/links"
cmp "$scratch/index.html" "$scratch/target"
# Regeneration is idempotent, including the per-page aria-current attributes.
mkdir "$scratch/idempotent"
cp "$root"/*.html "$scratch/idempotent/"
python3 "$root/.github/scripts/shared-chrome.py" --root "$scratch/idempotent"
for page in "$scratch/idempotent/"*.html; do
  cmp "$page" "$root/$(basename "$page")"
done
python3 "$root/.github/scripts/shared-chrome.py" --check --root "$scratch/idempotent"
echo 'shared-chrome: nested drift, symlink safety and idempotence pass'
