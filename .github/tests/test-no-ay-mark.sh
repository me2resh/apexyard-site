#!/usr/bin/env bash
#
# #310: no AY lettermark is left on the site.
#
# Checks:
#   - no served html or svg file holds an AY lettermark (">AY<" or "AY</text>");
#   - the creators kit avatars are real PNGs at 512x512 and 1024x1024;
#   - the changed placeholder SVGs keep a viewBox and hold no script, image,
#     foreignObject or external link.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass=0; fail=0
ok() { echo "  ok    $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; fail=$((fail + 1)); }
assert() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

no_ay() {
  ! grep -rlE --include='*.html' --include='*.svg' -e '>AY<' -e 'AY</text>' "$root" \
    --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=tests 2>/dev/null | grep .
}
assert "no served html or svg holds an AY lettermark" no_ay

avatars() {
  python3 -I - "$root" <<'PY'
import struct
import sys
from pathlib import Path

root = Path(sys.argv[1])
for n in (512, 1024):
    png = (root / 'brand' / ('apexyard-avatar-%d.png' % n)).read_bytes()
    assert png[:8] == b'\x89PNG\r\n\x1a\n', '%d avatar is not a PNG' % n
    assert struct.unpack('>II', png[16:24]) == (n, n), '%d avatar has the wrong size' % n
PY
}
assert "avatars are PNG files at 512x512 and 1024x1024" avatars

clean_placeholders() {
  python3 -I - "$root" <<'PY'
import re
import sys
from pathlib import Path

errors = []
for p in sorted((Path(sys.argv[1]) / 'img').glob('placeholder-*.svg')):
    text = p.read_text(encoding='utf-8')
    if not re.search(r'<svg\b[^>]*\sviewBox="[^"]+"', text):
        errors.append('%s has no viewBox' % p.name)
    for label, pattern in (
        ('script', r'<script\b'),
        ('image', r'<image\b'),
        ('foreignObject', r'<foreignObject\b'),
        ('external href', r'(?:xlink:)?href\s*='),
        ('@import', r'@import'),
    ):
        if re.search(pattern, text, re.I):
            errors.append('%s has %s' % (p.name, label))
for e in errors:
    print(e)
sys.exit(1 if errors else 0)
PY
}
assert "placeholder SVGs have a viewBox and no script, image or link" clean_placeholders

# Negative self-test: an AY lettermark must be caught.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"><text>AY</text></svg>\n' > "$tmp/bad.svg"
if grep -qE -e '>AY<' -e 'AY</text>' "$tmp/bad.svg"; then ok "an AY lettermark is detected"; else bad "an AY lettermark is detected"; fi

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
