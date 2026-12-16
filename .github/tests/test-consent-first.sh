#!/usr/bin/env bash
#
# #258. The live site loads Google Analytics only after consent and
# publishes a privacy page.
#
# Checks:
#   - no page has a static Google tag script; every page with the tag uses
#     the window.ayLoadAnalytics loader that runs only after Accept;
#   - the consent banner on every page links /privacy, not an outside policy;
#   - no page loads a font from a public font host;
#   - privacy.html exists, has its canonical URL, the cookie choice button
#     and a sitemap entry; the production build of privacy.html has no
#     Waitlist part (#268);
#   - the footer of each content page links /privacy;
#   - the home page sends a tracking event only after the tag loads: the
#     shared track() guard in product.js checks the loaded tag (#268);
#   - every published page, subfolders included, loads no public font and
#     no static Google tag.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }

has()    { grep -qF -- "$2" "$root/$1"; }
hasnt()  { ! grep -qF -- "$2" "$root/$1"; }
hasnt_re() { ! grep -qE -- "$2" "$root/$1"; }
hasnt_file() { ! grep -qF -- "$2" "$1"; }

for f in "$root"/*.html; do
  page=$(basename "$f")
  assert "$page: no static Google tag script" hasnt_re "$page" '<script[^>]*src="https://www\.googletagmanager\.com'
  if grep -qF 'G-G3EMR3CB02' "$f"; then
    assert "$page: Google tag loads through ayLoadAnalytics" has "$page" 'window.ayLoadAnalytics = function'
    assert "$page: loader runs only for a stored Accept" has "$page" "if (localStorage.getItem('ay-consent') === 'granted') window.ayLoadAnalytics();"
  fi
  if grep -qF 'id="consent"' "$f"; then
    assert "$page: banner links /privacy" has "$page" '<a href="/privacy">Privacy</a>.'
    assert "$page: banner has no outside policy link" hasnt "$page" 'policies.google.com/privacy'
    assert "$page: Accept calls the loader" has "$page" 'window.ayLoadAnalytics();'
  fi
  assert "$page: no public font host" hasnt_re "$page" 'fonts\.(googleapis|gstatic)\.com'
done

assert "privacy.html exists" test -f "$root/privacy.html"
assert "privacy.html: canonical /privacy" has privacy.html '<link rel="canonical" href="https://apexyard.ai/privacy">'
assert "privacy.html: cookie choice button" has privacy.html 'data-consent-reopen'
# #268: staging keeps the Waitlist part behind the gate feature. The
# production build (SITE_FEATURES_PRODUCTION=build) must not publish it.
prod=$(mktemp -d)
if bash "$root/.github/scripts/apply-features.sh" "$root" "$prod/site" build >/dev/null; then
  assert "privacy.html (production build): no Waitlist part" hasnt_file "$prod/site/privacy.html" 'item-waitlist'
else
  bad "the production build of the site runs"
fi
rm -rf "$prod"
# #268: privacy.html no longer has its own style block. site.css, which the
# page loads, hides every [hidden] element, owner facts included.
assert "privacy.html: loads site.css" has privacy.html '<link rel="stylesheet" href="/site.css">'
assert "site.css: owner facts with no value stay hidden" has site.css '[hidden] { display: none !important; }'
assert "sitemap lists /privacy" has sitemap.xml '<loc>https://apexyard.ai/privacy</loc>'

for page in index.html how-it-works.html skills.html architecture.html 404.html privacy.html; do
  assert "$page: footer links /privacy" python3 -I -c '
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"<footer\b.*?</footer>", s, re.S)
sys.exit(0 if m and "href=\"/privacy\"" in m.group(0) else 1)' "$root/$page"
done

# Every published page, in subfolders too (apexdock/), sends nothing to
# Google before consent: no static tag and no font from a public font host.
no_font_host()  { ! grep -qE 'fonts\.(googleapis|gstatic)\.com' "$1"; }
no_static_tag() { ! grep -qE '<script[^>]*src="https://www\.googletagmanager\.com' "$1"; }
pub=$(mktemp -d); trap 'rm -rf "$pub"' EXIT
if ! bash "$root/.github/scripts/public-tree.sh" "$root" "$pub/site" >/dev/null; then
  bad "the public tree builds"
fi
pages=0
while IFS= read -r f; do
  pages=$((pages + 1))
  rel=${f#"$pub/site"/}
  assert "$rel: no public font host" no_font_host "$f"
  assert "$rel: no static Google tag script" no_static_tag "$f"
done < <(find "$pub/site" -name '*.html' -type f)
assert "the published tree holds no apexdock pages (#299)" bash -c "! grep -q apexdock <<<\"\$(find \"\$1\" -name '*.html')\"" _ "$pub/site"
assert "the scan covers more than the top-level pages" test "$pages" -gt 7

# #268: index.html sends its events through track() in product.js. The
# guard there sends an event only after the tag loads.
assert "index.html: loads product.js" has index.html '<script src="/product.js" defer></script>'
assert "index.html: sends no event outside the guard" hasnt index.html "gtag('event'"
assert "product.js: events wait for the loaded tag" has product.js "return window.ayAnalyticsLoaded === true && typeof window.gtag === 'function';"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
