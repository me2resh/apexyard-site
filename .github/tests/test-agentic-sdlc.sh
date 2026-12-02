#!/usr/bin/env bash
#
# Guard for #218: the agentic SDLC page exists, works as a selector, stays
# unlinked and noindex, and names nothing paid.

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

if grep -Fq '<meta name="robots" content="noindex">' "$page"; then
  pass "page has noindex"
else
  fail_msg "page lacks noindex"
fi

# Nothing links to the page. The page and its own markdown alternate are exempt.
linked=$(grep -l 'agentic-sdlc' "$root"/*.html "$root"/*.md.gen "$root"/*.txt "$root"/*.xml "$root"/*.md \
  "$root"/site-*.js "$root"/staging-only.js 2>/dev/null | grep -v -e '/agentic-sdlc\.html$' -e '/agentic-sdlc\.md\.gen$' || true)
if [ -z "$linked" ]; then
  pass "no other page, sitemap or llms file mentions the page"
else
  fail_msg "page is listed in: $linked"
fi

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
