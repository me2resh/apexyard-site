#!/usr/bin/env bash
#
# #298: every page has a social card, and each card URL carries a version.
#
# Checks:
#   - each og/*.png is a PNG of 1200x630;
#   - each indexable page (top level and apexdock, no robots noindex) has
#     og:title, og:description, og:url, og:image, og:image:width,
#     og:image:height, twitter:card and twitter:image;
#   - each og:image and twitter:image is an absolute HTTPS URL of a card in
#     og/, with ?v= and the content hash of that card (og-version.sh --check);
#   - the three compare pages also have og:image:type and og:image:alt.
# A negative self-test changes one card and expects the version check to fail.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

python3 -I - "$root" <<'PY' || fail=1
import hashlib
import re
import struct
import sys
from pathlib import Path

root = Path(sys.argv[1])
errors = []
cards = {}
for p in sorted((root / 'og').glob('*.png')):
    data = p.read_bytes()
    if data[:8] != b'\x89PNG\r\n\x1a\n' or data[12:16] != b'IHDR':
        errors.append('%s is not a PNG' % p.name)
        continue
    w, h = struct.unpack('>II', data[16:24])
    if (w, h) != (1200, 630):
        errors.append('%s is %dx%d, not 1200x630' % (p.name, w, h))
    cards[p.stem] = hashlib.sha256(data).hexdigest()[:12]

REQUIRED = [('property', t) for t in ('og:title', 'og:description', 'og:url', 'og:image', 'og:image:width', 'og:image:height')]
REQUIRED += [('name', t) for t in ('twitter:card', 'twitter:image')]
COMPARE = ('vs-ai-code-review.html', 'vs-agent-frameworks.html', 'vs-branch-protection.html')
pages = sorted(root.glob('*.html')) + sorted((root / 'apexdock').rglob('*.html'))
for page in pages:
    rel = page.relative_to(root).as_posix()
    head = page.read_text(encoding='utf-8').split('</head>')[0]
    def value(attr, tag):
        m = re.search(r'<meta %s="%s" content="([^"]*)"' % (attr, re.escape(tag)), head)
        return m.group(1) if m else None
    indexable = not re.search(r'<meta name="robots" content="[^"]*noindex', head)
    required = ([] if not indexable else REQUIRED) + ([('property', 'og:image:type'), ('property', 'og:image:alt')] if rel in COMPARE else [])
    for attr, tag in required:
        if not value(attr, tag):
            errors.append('%s has no %s' % (rel, tag))
    for attr, tag in (('property', 'og:image'), ('name', 'twitter:image')):
        url = value(attr, tag)
        if not url:
            continue
        m = re.fullmatch(r'https://apexyard\.ai/og/([a-z0-9-]+)\.png\?v=([0-9a-f]{12})', url)
        if not m or m.group(1) not in cards:
            errors.append('%s %s is not an absolute versioned card URL: %s' % (rel, tag, url))
        elif m.group(2) != cards[m.group(1)]:
            errors.append('%s %s has an old version: %s' % (rel, tag, url))
    if value('property', 'og:image:width') not in (None, '1200') or value('property', 'og:image:height') not in (None, '630'):
        errors.append('%s states a card size that is not 1200x630' % rel)

for e in errors:
    print('  FAIL  ' + e)
print('  %s    %d pages, %d cards' % ('ok' if not errors else '--', len(pages), len(cards)))
sys.exit(1 if errors else 0)
PY

if bash "$root/.github/scripts/og-version.sh" --check >/dev/null; then
  echo "  ok    og-version.sh --check: every card URL has the current version"
else
  echo "  FAIL  og-version.sh --check: run .github/scripts/og-version.sh"; fail=1
fi

# Negative self-test: a changed card must make the version check fail.
mkdir -p "$tmp/site/og" "$tmp/site/docs-site"
cp "$root"/og/*.png "$tmp/site/og/"
cp "$root/vs-branch-protection.html" "$tmp/site/"
printf 'x' >> "$tmp/site/og/index.png"
if bash "$root/.github/scripts/og-version.sh" --check --root "$tmp/site" >/dev/null; then
  echo "  FAIL  self-test: a changed card keeps its old URL version"; fail=1
else
  echo "  ok    self-test: a changed card needs a new URL version"
fi

exit "$fail"
