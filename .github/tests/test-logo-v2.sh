#!/usr/bin/env bash
#
# #304: the v2 Ticket logo.
#
# Checks:
#   - the logo and favicon SVGs are clean: a viewBox, and no script, image,
#     foreignObject, external link, @import or external font;
#   - the SVGs hold no text, so no font is needed;
#   - the old monogram path is gone from every file, and the v2 path is in the
#     brand mark, the favicon and the docs mark;
#   - favicon.svg and brand/favicon.svg are the same file;
#   - apple-touch-icon.png is 180x180 and favicon.ico holds 16, 32 and 48 px;
#   - the header and footer brand of each page keeps the name "ApexYard";
#   - every og:image and twitter:image of the home card uses the versioned URL.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass=0; fail=0
ok() { echo "  ok    $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; fail=$((fail + 1)); }
assert() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

svgs=("$root"/brand/*.svg "$root/favicon.svg")

clean_svgs() {
  python3 -I - "${svgs[@]}" <<'PY'
import re
import sys
from pathlib import Path

errors = []
for name in sys.argv[1:]:
    p = Path(name)
    text = p.read_text(encoding='utf-8')
    if not re.search(r'<svg\b[^>]*\sviewBox="[^"]+"', text):
        errors.append('%s has no viewBox' % p.name)
    for label, pattern in (
        ('script', r'<script\b'),
        ('image', r'<image\b'),
        ('foreignObject', r'<foreignObject\b'),
        ('text', r'<text\b'),
        ('external href', r'(?:xlink:)?href\s*='),
        ('external url()', r'url\(\s*[\'"]?(?!#)'),
        ('@import', r'@import'),
        ('font-face', r'@font-face'),
        ('font-family', r'font-family'),
        ('event handler', r'\son[a-z]+\s*='),
    ):
        if re.search(pattern, text, re.I):
            errors.append('%s has %s' % (p.name, label))
for e in errors:
    print(e)
sys.exit(1 if errors else 0)
PY
}
assert "logo and favicon SVGs are clean (viewBox, no script, image, font or link)" clean_svgs

svg_count() { [ "${#svgs[@]}" -ge 5 ]; }
assert "five or more logo and favicon SVGs are checked" svg_count

new_mark() {
  grep -Fq 'M29 6 H35 L62 54 V58 H48 V40 H38 L32 29 L26 40 H16 V58 H2 V54 Z' "$root/brand/apexyard-mark.svg" \
    && grep -Fq 'M29 6 H35 L62 54 V58 H48 V40 H38 L32 29 L26 40 H16 V58 H2 V54 Z' "$root/docs-site/src/components/Mark.astro"
}
assert "brand mark and docs mark use the v2 Ticket path" new_mark

favicon_new() { grep -Fq 'M7.25 1 H8.75 L16 14' "$root/favicon.svg"; }
assert "favicon.svg uses the v2 small-size cut" favicon_new

same_favicon() { cmp -s "$root/favicon.svg" "$root/brand/favicon.svg"; }
assert "favicon.svg and brand/favicon.svg are the same file" same_favicon

no_old_mark() {
  ! grep -rlF -e 'M32 4 L62 58' -e 'M24.6 50 L39.4 50' "$root" \
    --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=tests 2>/dev/null | grep .
}
assert "the old monogram path is in no file" no_old_mark

keeps_name() {
  grep -q 'aria-label="ApexYard"' "$root/favicon.svg" \
    && grep -q 'aria-label="ApexYard"' "$root/brand/apexyard-mark.svg"
}
assert "the mark SVGs keep the accessible name ApexYard" keeps_name

icons_ok() {
  python3 -I - "$root" <<'PY'
import struct
import sys
from pathlib import Path

root = Path(sys.argv[1])
png = (root / 'apple-touch-icon.png').read_bytes()
assert png[:8] == b'\x89PNG\r\n\x1a\n', 'apple-touch-icon.png is not a PNG'
assert struct.unpack('>II', png[16:24]) == (180, 180), 'apple-touch-icon.png is not 180x180'
ico = (root / 'favicon.ico').read_bytes()
reserved, kind, count = struct.unpack('<HHH', ico[:6])
assert (reserved, kind) == (0, 1), 'favicon.ico is not an icon file'
sizes = sorted(ico[6 + 16 * i] or 256 for i in range(count))
assert sizes == [16, 32, 48], 'favicon.ico sizes are %s' % sizes
PY
}
assert "apple-touch-icon.png is 180x180 and favicon.ico holds 16, 32 and 48 px" icons_ok

brand_names() {
  python3 -I - "$root" <<'PY'
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
errors, seen = [], 0
for page in sorted(root.glob('*.html')):
    text = page.read_text(encoding='utf-8')
    for m in re.finditer(r'<a [^>]*class="brand[^"]*"[^>]*>.*?</a>', text, re.S):
        tag = m.group(0)
        seen += 1
        if 'aria-label="ApexYard home"' not in tag:
            errors.append('%s: brand link has no "ApexYard home" name' % page.name)
        if '<span class="brand__word">ApexYard</span>' not in tag:
            errors.append('%s: brand link has no ApexYard wordmark' % page.name)
        if 'src="/brand/apexyard-mark.svg"' not in tag or 'alt=""' not in tag:
            errors.append('%s: brand mark is not the v2 asset with empty alt' % page.name)
if seen < 2:
    errors.append('fewer than two brand links found')
for e in errors:
    print(e)
sys.exit(1 if errors else 0)
PY
}
assert "header and footer brand links keep the name ApexYard and the v2 mark" brand_names

card_urls() {
  python3 -I - "$root" <<'PY'
import hashlib
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
old = ('0e59d51c5dfa', '0a873077081e')
home = hashlib.sha256((root / 'og' / 'index.png').read_bytes()).hexdigest()[:12]
errors, seen = [], 0
files = sorted(root.glob('*.html')) + [root / 'docs-site' / 'astro.config.mjs']
for f in files:
    text = f.read_text(encoding='utf-8')
    for v in old:
        if v in text:
            errors.append('%s still has the old card version %s' % (f.name, v))
    for m in re.finditer(r'https://apexyard\.ai/og/index\.png\?v=([0-9a-f]+)', text):
        seen += 1
        if m.group(1) != home:
            errors.append('%s: home card version %s, expected %s' % (f.name, m.group(1), home))
if seen < 20:
    errors.append('only %d home card URLs found' % seen)
for e in errors:
    print(e)
sys.exit(1 if errors else 0)
PY
}
assert "every home card URL has the bumped version and no old version is left" card_urls

jsonld_image() { grep -Fq '"image": "https://apexyard.ai/brand/apexyard-mark.svg"' "$root/index.html"; }
assert "the JSON-LD image points to the v2 mark" jsonld_image

# Negative self-test: a script in an SVG must fail the clean check.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '<svg xmlns="http://www.w3.org/2000/svg"><script>1</script></svg>\n' > "$tmp/bad.svg"
svgs=("$tmp/bad.svg")
if clean_svgs >/dev/null 2>&1; then bad "an unclean SVG is rejected"; else ok "an unclean SVG is rejected"; fi

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
