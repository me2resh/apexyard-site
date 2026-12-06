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
assert re.findall(r'<a[^>]*>(.*?)</a>', nav) == ['Build', 'Gate', 'Readiness', 'Pricing', 'Agent SDLC', 'Docs', 'Log in']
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
