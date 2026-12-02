#!/usr/bin/env bash
#
# Guard for #218: the agentic SDLC page exists, works as a selector, is
# linked from the site nav, footer and home page, is listed for search and
# agents, and names nothing paid. The owner chose on 2 Dec 2026 to make the
# page visible and indexable.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
fail=0

pass() { printf 'PASS  %s\n' "$1"; }
fail_msg() { printf 'FAIL  %s\n' "$1"; fail=1; }

page="$root/agentic-sdlc.html"
md="$root/agentic-sdlc.md.gen"

if [ -f "$page" ] && grep -Fq '<h1 id="page-h">Same life cycle. Different hands.</h1>' "$page"; then
  pass "page exists with the H1"
else
  fail_msg "page missing or H1 changed"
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
     && grep -Eq '^[[:space:]]*<a href="/agentic-sdlc">Agentic SDLC</a>$' "$f"; then
    pass "$name links to the page in the nav and the footer"
  else
    fail_msg "$name lacks the nav or footer link"
  fi
done

if grep -Fq 'class="hero-crew__more"><a href="/agentic-sdlc">' "$root/index.html"; then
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

if grep -Fq 'Review' "$md" && [ "$(grep -c '^### [1-7]\. ' "$md")" = "7" ]; then
  pass "markdown alternate holds all seven phases"
else
  fail_msg "markdown alternate does not hold seven phases"
fi

exit "$fail"
