#!/usr/bin/env bash
#
# Put a content version on each social card URL (#298).
#
# WHY THIS EXISTS
# LinkedIn and other sites keep a share preview for each image URL. When a
# card changes and its URL stays the same, they show the old card. This
# script writes the first 12 hex digits of the SHA-256 of each og/<card>.png
# into every URL of that card, as a query: og/index.png?v=<hash>. A new card
# gives a new URL, so the sites fetch the new image.
#
# og/render.sh runs this script after it renders the cards.
# .github/tests/test-og-cards.sh runs it with --check.
#
# Usage: og-version.sh [--check] [--root <dir>]
#   --check  change no file. Exit 1 if a card URL has no version or an old one.
#
# Files: top-level *.html, apexdock/**/*.html and docs-site/astro.config.mjs.

set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
check=0
while [ $# -gt 0 ]; do
  case "$1" in
    --check) check=1 ;;
    --root) root=${2:?--root needs a folder}; shift ;;
    *) echo "usage: og-version.sh [--check] [--root <dir>]" >&2; exit 2 ;;
  esac
  shift
done

python3 -I - "$root" "$check" <<'PY'
import hashlib
import re
import sys
from pathlib import Path

root, check = Path(sys.argv[1]), sys.argv[2] == '1'
cards = {p.stem: hashlib.sha256(p.read_bytes()).hexdigest()[:12] for p in sorted((root / 'og').glob('*.png'))}
if not cards:
    sys.exit('og-version: no og/*.png in ' + str(root))
URL = re.compile(r'https://apexyard\.ai/og/([a-z0-9-]+)\.png(?:\?v=[0-9a-f]*)?')
files = sorted(root.glob('*.html')) + sorted((root / 'apexdock').rglob('*.html'))
files.append(root / 'docs-site' / 'astro.config.mjs')
stale, changed = [], []
for path in files:
    if not path.is_file():
        continue
    text = path.read_text(encoding='utf-8')
    def versioned(m):
        name = m.group(1)
        if name not in cards:
            stale.append('%s: no card og/%s.png' % (path.relative_to(root), name))
            return m.group(0)
        return 'https://apexyard.ai/og/%s.png?v=%s' % (name, cards[name])
    new = URL.sub(versioned, text)
    if new != text:
        changed.append(str(path.relative_to(root)))
        if not check:
            path.write_text(new, encoding='utf-8')
if check:
    for name in changed:
        print('og-version: %s has a card URL with no version or an old version' % name)
for line in stale:
    print('og-version: ' + line)
if stale or (check and changed):
    sys.exit(1)
print('og-version: %s %d file(s); cards: %s' % ('checked' if check else 'updated', len(changed) if not check else len(files),
      ', '.join('%s=%s' % kv for kv in cards.items())))
PY
