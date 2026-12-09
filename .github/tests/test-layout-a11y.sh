#!/usr/bin/env bash
#
# #236. Layout and accessibility fixes from the 2 Dec 2026 audits.
#
# Checks:
#   - A1: each page puts the cookie banner immediately after </main>, and
#     the banner scripts reserve scroll space for it;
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

banner_after_main() {
  python3 -I - "$root" <<'PY'
import glob, os, re, sys
bad = []
for path in sorted(glob.glob(os.path.join(sys.argv[1], '*.html'))):
    page = open(path, encoding='utf-8').read()
    if 'id="consent"' not in page:
        continue
    main = page.find('</main>')
    if main < 0:
        bad.append(os.path.basename(path) + '(no main)')
        continue
    after = re.sub(r'<!--.*?-->', '', page[main + len('</main>'):], flags=re.S).lstrip()
    if not after.startswith('<div id="consent"'):
        bad.append(os.path.basename(path))
if bad:
    print('    banner not after main in: ' + ' '.join(bad))
sys.exit(1 if bad else 0)
PY
}
assert "every banner comes immediately after main" banner_after_main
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
  grep -Fq '<ul class="harness harness--ask" aria-hidden="true"><li><span class="harness__mark harness__mark--claudecode"></span>Claude Code</li><li><img class="harness__logo harness__logo--light" src="/img/harness/openai-blossom-black.svg" alt=""><img class="harness__logo harness__logo--dark" src="/img/harness/openai-blossom-white.svg" alt="">Codex</li><li><span class="harness__mark harness__mark--cursor"></span>Cursor</li></ul>' "$root/index.html"
}
assert "the ask card shows Claude Code, Codex and Cursor, each with its name" ask_three
no_name_only_class() { ! grep -Fq 'harness__name' "$root/index.html" "$root/site.css"; }
assert "no mark row uses a separate name style" no_name_only_class
assert "marks are painted in the text colour" has "$root/site.css" 'background-color: var(--ink); -webkit-mask: var(--mark)'
assert "README credits the marks" has "$root/README.md" 'simple-icons 16.39.0 (CC0-1.0)'
no_cdn() { ! grep -Eq 'cdn\.jsdelivr|unpkg\.com|cdn\.simpleicons' "$root/index.html" "$root/site.css"; }
assert "no CDN loads the marks" no_cdn


# #242: the official OpenAI Blossom, unmodified, switched by theme.
blossom_hash() {
  [ "$(shasum -a 256 "$root/img/harness/openai-blossom-black.svg" | cut -d' ' -f1)" = 75c1e9fffa5e8c437bec1d67197a73992bca45d166c6ff23215185dea8fae92a ] &&
  [ "$(shasum -a 256 "$root/img/harness/openai-blossom-white.svg" | cut -d' ' -f1)" = 01d158767c4eec0e47bd617e67759c33da0accd1438be1a8d29dfdb99ce87285 ]
}
assert "the Blossom files match the official SHA-256" blossom_hash
blossom_rows() { [ "$(grep -Fo 'src="/img/harness/openai-blossom-black.svg" alt=""' "$root/index.html" | wc -l)" -eq 2 ] && [ "$(grep -Fo 'src="/img/harness/openai-blossom-white.svg" alt=""' "$root/index.html" | wc -l)" -eq 2 ]; }
assert "the hero row and the ask card each use both Blossom files" blossom_rows
blossom_no_recolour() {
  python3 -I "$root/.github/tests/check-blossom-css.py" "$root/site.css"
}
assert "no CSS applies mask, filter or fill to the Blossom" blossom_no_recolour
blossom_switch() {
  has "$root/site.css" ':root[data-theme="dark"] .harness__logo--light { display: none; }' &&
  has "$root/site.css" ':root:not([data-theme="light"]) .harness__logo--light { display: none; }' &&
  has "$root/site.css" '.harness__logo--dark { display: none; }'
}
assert "the light and dark switch follows data-theme and the system setting" blossom_switch
blossom_three_inline_block() { [ "$(grep -Fc 'harness__logo--dark { display: inline-block; }' "$root/site.css")" -eq 3 ]; }
assert "three theme rules show the white file" blossom_three_inline_block
assert "the dark ask card always shows the white Blossom" has "$root/site.css" ':root:root .harness--ask .harness__logo--dark { display: inline-block; }'
assert "README carries the OpenAI trademark credit" has "$root/README.md" "The OpenAI Blossom is a trademark of OpenAI, used as provided in OpenAI's logo pack."

# The game page footer is a flex row. It must wrap so the extra footer
# links do not overflow a narrow phone screen (#244).
game_footer_wraps() { grep -A3 '^  footer{' "$root/game.html" | grep -q 'flex-wrap:wrap'; }
assert "the game page footer wraps on narrow screens" game_footer_wraps

# The shared footer names comparison topics under one group heading (#256).
footer_compare_labels() {
  python3 -I - "$root/index.html" <<'PY'
import re, sys
page = open(sys.argv[1], encoding="utf-8").read()
nav = re.search(r'<nav class="ftr__nav"[^>]*>(.*?)</nav>', page, re.S)
if not nav or ">How it compares</h2>" not in nav.group(1):
    sys.exit(1)
links = re.findall(r'<a\b[^>]*href="([^"]*)"[^>]*>(.*?)</a>', nav.group(1), re.S)
labels = [re.sub(r"<[^>]+>", "", t).strip() for _, t in links]
if len(labels) != len(set(labels)):
    sys.exit(1)
for href, text in links:
    if href.startswith("/vs-") and not re.fullmatch(r"(?:AI code review|Branch protection|Agent frameworks)", text.strip()):
        sys.exit(1)
PY
}
assert "each home footer comparison link names its topic and no footer label repeats" footer_compare_labels

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
