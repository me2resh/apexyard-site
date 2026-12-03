#!/usr/bin/env bash
#
# Guard for #238 (step 7): each page in the Pages table of docs/keywords.md
# holds at least one term of its audience in its title or meta description.
# Root pages: the <title> and <meta name="description"> of the HTML file.
# docs: pages: the title and description in docs-site/content-map.mjs.
# A negative self-test removes the terms from one title and expects a failure.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The docs titles and descriptions, as JSON. content-map.mjs has no imports.
if ! node --input-type=module -e "
import { SECTIONS } from '$root/docs-site/content-map.mjs';
const out = {};
for (const s of SECTIONS) for (const g of s.groups) for (const p of (g.pages || [])) out[p.slug] = [p.title, p.description || ''];
process.stdout.write(JSON.stringify(out));
" > "$tmp/docs.json"; then
  echo "  FAIL  cannot read docs-site/content-map.mjs"
  exit 1
fi

check() { # <keywords.md> <site root>
  python3 -I - "$1" "$2" "$tmp/docs.json" <<'PY'
import html, json, re, sys
from pathlib import Path
kw_path, site, docs_json = sys.argv[1:4]
text = open(kw_path, encoding="utf-8").read()
docs = json.load(open(docs_json, encoding="utf-8"))
errors = []

def section(name):
    m = re.search(r"^## " + re.escape(name) + r"\n(.*?)(?=^## |\Z)", text, re.S | re.M)
    return [t.strip() for t in re.findall(r"^- (.+)$", m.group(1), re.M)] if m else []

terms = {"engineering leaders": section("Engineering leaders"), "developers": section("Developers")}
for k, v in terms.items():
    if not v:
        errors.append(f"keywords.md: no terms for {k}")

rows = re.findall(r"^\| `([^`]+)` \| ([^|]+?) \|$", text, re.M)
if not rows:
    errors.append("keywords.md: no Pages table rows")

def head(page):
    src = (Path(site) / page).read_text(encoding="utf-8")
    t = re.search(r"<title>(.*?)</title>", src, re.S)
    d = re.search(r'<meta name="description" content="([^"]*)"', src)
    return html.unescape(t.group(1)) if t else "", html.unescape(d.group(1)) if d else ""

for page, audience in rows:
    aud = audience.strip().lower()
    if aud not in terms:
        errors.append(f"{page}: unknown audience '{audience}'")
        continue
    if page.startswith("docs:"):
        slug = page[5:]
        if slug not in docs:
            errors.append(f"{page}: no such page in content-map.mjs")
            continue
        title, desc = docs[slug]
    else:
        if not (Path(site) / page).is_file():
            errors.append(f"{page}: no such file")
            continue
        title, desc = head(page)
    hay = f"{title} {desc}"
    hits = [t for t in terms[aud] if re.search(r"(?<![\w-])" + re.escape(t) + r"(?![\w-])", hay, re.I)]
    if not hits:
        errors.append(f"{page}: title and description hold no {aud} term")
    else:
        print(f"  ok    {page}: {', '.join(hits)}")

for e in errors:
    print("  FAIL  " + e)
print(f"keywords: {len(rows)} page(s), {len(errors)} problem(s)")
sys.exit(1 if errors else 0)
PY
}

fail=0
check "$root/docs/keywords.md" "$root" || fail=1

# Negative self-test: a home page with no leader term must fail.
mkdir -p "$tmp/site"
cp "$root/agentic-sdlc.html" "$tmp/site/"
sed -e 's#<title>[^<]*</title>#<title>ApexYard</title>#' \
    -e 's#<meta name="description" content="[^"]*"#<meta name="description" content="A page."#' \
    "$root/index.html" > "$tmp/site/index.html"
if check "$root/docs/keywords.md" "$tmp/site" > "$tmp/neg.log" 2>&1; then
  echo "  FAIL  negative self-test: a page with no term was accepted"
  fail=1
else
  echo "  PASS  negative self-test: a page with no term fails"
fi

exit "$fail"
