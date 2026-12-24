#!/usr/bin/env bash
#
# Guard for #218: the Agent SDLC page exists, works as a selector, is
# linked from the site nav, footer and home page, is listed for search and
# agents, and names nothing paid. The owner chose on 2 Dec 2026 to make the
# page visible and indexable. #311 names it "The Agent SDLC in ApexYard"
# and keeps the URL. The page links to agentsdlc.ai for the Agent SDLC
# standards family.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
fail=0

pass() { printf 'PASS  %s\n' "$1"; }
fail_msg() { printf 'FAIL  %s\n' "$1"; fail=1; }

page="$root/agentic-sdlc.html"
md="$root/agentic-sdlc.md.gen"

if [ -f "$page" ] && grep -Fq '<h1 id="page-h">The Agent SDLC in ApexYard</h1>' "$page" \
   && grep -Fq '<title>The Agent SDLC in ApexYard</title>' "$page"; then
  pass "page exists with the title and the H1"
else
  fail_msg "page missing, or the title or H1 changed"
fi

# #311: the page is named "The Agent SDLC in ApexYard" in the title, h1,
# social titles and JSON-LD, and the lead links once to agentsdlc.ai.
lead=$(grep -F 'class="sdlc-lead"' "$page")
if grep -Fq '<a href="https://agentsdlc.ai/" target="_blank" rel="noopener">Agent SDLC standards family' "$page" \
   && [ "$(printf '%s' "$lead" | grep -o 'agentsdlc.ai' | wc -l | tr -d ' ')" = 1 ] \
   && printf '%s' "$lead" | grep -Fq 'ORBIT and AgDR' \
   && grep -Fq '[Agent SDLC standards family](https://agentsdlc.ai/)' "$md" \
   && grep -Fq '<meta property="og:title" content="The Agent SDLC in ApexYard">' "$page" \
   && grep -Fq '<meta name="twitter:title" content="The Agent SDLC in ApexYard">' "$page" \
   && grep -Fq '"headline": "The Agent SDLC in ApexYard"' "$page" \
   && grep -Fq '"name": "The Agent SDLC in ApexYard", "item"' "$page" \
   && grep -Fq '<span class="sdlc-pill">apexyard / agent sdlc</span>' "$page" \
   && head -1 "$md" | grep -Fxq '# The Agent SDLC in ApexYard' \
   && ! grep -qiE 'delivery phases([<]|[^ ]| with)' "$root"/*.html \
   && ! grep -rqi 'Delivery phases' "$root"/*.md.gen "$root"/llms.txt "$root"/llms-full.txt "$root"/docs-site/src/components/SiteNav.astro; then
  pass "page uses the Agent SDLC name and links once to agentsdlc.ai in the lead"
else
  fail_msg "page lacks the Agent SDLC name or the single agentsdlc.ai lead link"
fi

buttons=$(grep -o '<button type="button" class="sdlc-pick" aria-pressed="' "$page" | wc -l | tr -d ' ')
if [ "$buttons" = "7" ]; then
  pass "seven phase buttons with aria-pressed"
else
  fail_msg "expected 7 phase buttons with aria-pressed, found $buttons"
fi

if grep -Fq 'name="robots"' "$page"; then
  fail_msg "page still has a robots meta tag"
else
  pass "page has no robots meta tag"
fi

# Every top-level page with the site nav links to the page in the nav and in the footer.
for f in "$root"/*.html; do
  grep -q 'id="site-nav"' "$f" || continue
  name=$(basename "$f")
  if grep -q '<nav class="nav" id="site-nav"[^>]*>.*<a href="/agentic-sdlc"' "$f" \
     && grep -Eq '^[[:space:]]*<li><a href="/agentic-sdlc"( aria-current="page")?>Agent SDLC</a></li>$' "$f"; then
    pass "$name links to the page in the nav and the footer"
  else
    fail_msg "$name lacks the nav or footer link"
  fi
done

if grep -Fq '<p class="faq__more"><a href="/agentic-sdlc">See how agents change each phase<' "$root/index.html"; then
  pass "home page hero links to the page"
else
  fail_msg "home page hero lacks the link"
fi

for f in sitemap.xml llms.txt llms-full.txt; do
  if grep -Fq 'https://apexyard.ai/agentic-sdlc' "$root/$f"; then
    pass "$f lists the page"
  else
    fail_msg "$f does not list the page"
  fi
done

# The shared site header and footer carry the feature-gated nav, so check the
# page's own content: the part between <main> and </main>, and the markdown.
body=$(sed -n '/<main id="main">/,/<\/main>/p' "$page")
for pair in "page content:$body" "markdown alternate:$(cat "$md")"; do
  label=${pair%%:*}
  text=${pair#*:}
  if printf '%s\n' "$text" | grep -Eiq 'GitHub App|Keel|/pricing|[[:space:]]plans|(^|[^A-Za-z])price|(^|[^A-Za-z])paid([^A-Za-z]|$)'; then
    fail_msg "$label names a paid product, price or plan"
  else
    pass "$label names no paid product, price or plan"
  fi
done

# The closing section has the same Star on GitHub button as the home hero (#231),
# next to Install ApexYard, and the page loads gh-stars.js for the live count.
close=$(sed -n '/class="sdlc-close__keys"/,/<\/div>/p' "$page")
star=$(printf '%s\n' "$close" | grep -F 'data-gh-stars>')
if [[ "$star" == *'class="btn btn--quiet gh-star" href="https://github.com/me2resh/apexyard" target="_blank" rel="noopener" data-gh-stars>'* ]] \
   && [[ "$star" == *'<span>Star on GitHub</span>'* ]] \
   && [[ "$star" == *'<span class="gh-star__count is-loading" data-gh-stars-count aria-hidden="true"></span>'* ]] \
   && [[ "$star" == *'<span class="vh"> (opens in a new tab)</span></a>'* ]] \
   && printf '%s\n' "$close" | grep -Fq '<a class="btn btn--primary" href="/#install">Install ApexYard</a>' \
   && grep -Fq '<script src="/gh-stars.js" defer></script>' "$page" \
   && ! grep -Fq 'Read the code on GitHub' "$page" "$md"; then
  pass "closing section has the Star on GitHub button and loads gh-stars.js"
else
  fail_msg "closing section lacks the data-gh-stars button, Install ApexYard or gh-stars.js"
fi

if grep -Fq 'Review' "$md" && [ "$(grep -c '^### [1-7]\. ' "$md")" = "7" ]; then
  pass "markdown alternate holds all seven phases"
else
  fail_msg "markdown alternate does not hold seven phases"
fi

# #236 (S2, G8, A4, A3, S3): page metadata in the production build.
built=$(mktemp -d "${TMPDIR:-/tmp}/sdlc-meta.XXXXXX")
"$root/.github/scripts/apply-features.sh" "$root" "$built/site" build >/dev/null
if python3 -I - "$built/site/agentic-sdlc.html" <<'PY'
import json, re, sys
page = open(sys.argv[1], encoding='utf-8').read()
for tag in ('og:type', 'og:url', 'og:title', 'og:description', 'og:image'):
    assert f'<meta property="{tag}" content="' in page, tag
for tag in ('twitter:card', 'twitter:title', 'twitter:description', 'twitter:image'):
    assert f'<meta name="{tag}" content="' in page, tag
blocks = [json.loads(b) for b in re.findall(r'<script type="application/ld\+json">(.*?)</script>', page, re.S)]
art = [b for b in blocks if b.get('@type') == 'TechArticle']
assert art, 'no TechArticle'
a = art[0]
assert a['author']['name'], 'author'
assert a['publisher'] == {'@id': 'https://apexscript.com/#organization'}, 'publisher'
org = [b for b in blocks if b.get('@type') == 'Organization']
assert org and org[0] == {'@context': 'https://schema.org', '@type': 'Organization', '@id': 'https://apexscript.com/#organization', 'name': 'ApexScript', 'legalName': 'ApexScript Ltd', 'url': 'https://apexscript.com/'}, 'organization'
assert re.fullmatch(r'\d{4}-\d{2}-\d{2}', a['datePublished']) and re.fullmatch(r'\d{4}-\d{2}-\d{2}', a['dateModified'])
assert a['url'] == 'https://apexyard.ai/agentic-sdlc'
PY
then
  pass "built page has og, twitter and TechArticle JSON-LD with author, publisher and dates"
else
  fail_msg "built page lacks og, twitter or TechArticle metadata"
fi
rm -rf "$built"

if grep -F '.sdlc-pick[aria-pressed="true"] .sdlc-num' "$page" | grep -Fq 'opacity'; then
  fail_msg "the selected phase number still has an opacity (A4)"
else
  pass "the selected phase number has full opacity"
fi
if grep -Fq '<meta name="robots" content="noindex">' "$root/how-it-works.html" && ! grep -Fq 'apexyard.ai/how-it-works<' "$root/sitemap.xml"; then
  pass "how-it-works is noindex and out of the sitemap"
else
  fail_msg "how-it-works is an orphan page that search engines can index (S3)"
fi

exit "$fail"
