#!/usr/bin/env bash
#
# #236. Layout and accessibility fixes from the 2 Dec 2026 audits.
#
# Checks:
#   - A1: each page puts the cookie banner right after the skip link (or
#     first in the body), and the banner scripts reserve scroll space for it;
#   - A2: the hero uses the lighter focus colour in the dark theme;
#   - step 10: the pinned question cards share row heights on two columns;
#   - step 11: the harness marks are local files, painted in the text colour,
#     hidden from assistive technology, and credited in the README.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass=0
fail=0
ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }
has() { grep -Fq -- "$2" "$1"; }

banner_first() {
  python3 -I - "$root" <<'PY'
import glob, os, re, sys
bad = []
for path in sorted(glob.glob(os.path.join(sys.argv[1], '*.html'))):
    page = open(path, encoding='utf-8').read()
    if 'id="consent"' not in page:
        continue
    body = page[re.search(r'<body[^>]*>', page).end():]
    body = re.sub(r'<a href="#main" class="skip">Skip to content</a>', '', body, count=1)
    body = re.sub(r'<!--.*?-->', '', body, flags=re.S).lstrip()
    if not body.startswith('<div id="consent"'):
        bad.append(os.path.basename(path))
if bad:
    print('    banner not first in: ' + ' '.join(bad))
sys.exit(1 if bad else 0)
PY
}
assert "every banner comes right after the skip link" banner_first
assert "product.js reserves scroll space for the banner" \
  has "$root/product.js" "document.documentElement.style.scrollPaddingBottom = banner.hidden ? '' : (banner.offsetHeight + 16) + 'px';"
inline_pad() {
  local f hits=""
  for f in "$root"/*.html; do
    grep -Fq "var KEY = 'ay-consent';" "$f" || continue
    grep -Fq "document.documentElement.style.scrollPaddingBottom = el.hidden ? '' : (el.offsetHeight + 16) + 'px';" "$f" || hits="$hits $(basename "$f")"
  done
  [ -z "$hits" ] || { echo "    missing in:$hits"; return 1; }
}
assert "inline banner scripts reserve scroll space" inline_pad
assert "product.js lets the page foot scroll above the banner" \
  has "$root/product.js" "document.body.style.paddingBottom = banner.hidden ? '' : banner.offsetHeight + 'px';"

assert "dark theme hero focus uses --named-lit" has "$root/site.css" ':root[data-theme="dark"] .hero { --focus: var(--named-lit); }'
assert "system dark theme hero focus uses --named-lit" has "$root/site.css" ':root:not([data-theme="light"]) .hero { --focus: var(--named-lit); }'

assert "pinned cards share rows with subgrid" \
  has "$root/site.css" '.faq__card { display: grid; grid-row: span 4; grid-template-rows: subgrid;'
subgrid_two_columns_only() {
  awk '/^@media \(min-width: 900px\) \{$/,/^\}$/' "$root/site.css" | grep -Fq 'grid-template-rows: subgrid'
}
assert "the subgrid applies on two columns only" subgrid_two_columns_only

marks_ok() {
  local slug
  for slug in claudecode cursor opencode pi; do
    [ -f "$root/img/harness/$slug.svg" ] || { echo "    no img/harness/$slug.svg"; return 1; }
    grep -Fq "<title>" "$root/img/harness/$slug.svg" || { echo "    $slug.svg is not the package file"; return 1; }
    grep -Fq ".harness__mark--$slug { --mark: url(/img/harness/$slug.svg); }" "$root/site.css" || { echo "    no CSS for $slug"; return 1; }
  done
}
assert "four local harness marks with CSS masks" marks_ok
hero_row() { awk '/<ul class="harness" aria-hidden="true">/,/<\/ul>/' "$root/index.html"; }
hero_six() {
  local r
  r=$(hero_row)
  [ "$(grep -c '<li>' <<<"$r")" -eq 6 ] &&
    for n in 'Claude Code' Codex Cursor OpenCode Pi omp; do grep -Fq "$n</li>" <<<"$r" || return 1; done
}
assert "the hero row names all six tools" hero_six
# Owner, 3 Dec 2026: the ask card row uses the hero row style, a mark (where
# one exists) and then the visible name.
ask_three() {
  grep -Fq '<ul class="harness harness--ask" aria-hidden="true"><li><span class="harness__mark harness__mark--claudecode"></span>Claude Code</li><li>Codex</li><li><span class="harness__mark harness__mark--cursor"></span>Cursor</li></ul>' "$root/index.html"
}
assert "the ask card shows Claude Code, Codex and Cursor, each with its name" ask_three
no_name_only_class() { ! grep -Fq 'harness__name' "$root/index.html" "$root/site.css"; }
assert "no mark row uses a separate name style" no_name_only_class
assert "marks are painted in the text colour" has "$root/site.css" 'background-color: var(--ink); -webkit-mask: var(--mark)'
assert "README credits the marks" has "$root/README.md" 'simple-icons 16.39.0 (CC0-1.0)'
no_cdn() { ! grep -Eq 'cdn\.jsdelivr|unpkg\.com|cdn\.simpleicons' "$root/index.html" "$root/site.css"; }
assert "no CDN loads the marks" no_cdn

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
