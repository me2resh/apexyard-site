#!/usr/bin/env bash
#
# Guard for #238: each new answer in the home questions has a claims mapping.
# .github/evidence/faq-claims.tsv ties each claim to a framework file and a
# string that the file holds at a pinned release.
#
# Offline checks (always):
#   - every question that #238 added has at least one row;
#   - each row names a question that is on index.html and in the FAQPage
#     JSON-LD, and its claim is in that answer, in both places;
#   - each row names a source path and a source text.
# Source checks (with APEXYARD_REPO set to a framework clone):
#   - the pinned ref exists, and each source file holds its source text there.
#
# A negative self-test changes one claim and expects a failure.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
map="$root/.github/evidence/faq-claims.tsv"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

check() { # <index.html> <mapping file>
  python3 -I - "$1" "$2" "${APEXYARD_REPO:-}" <<'PY'
import html, json, re, subprocess, sys
page_path, map_path, repo = sys.argv[1:4]
page = open(page_path, encoding="utf-8").read()
errors = []

REQUIRED = [
    "How do I stop an AI agent merging code without review?",
    "Does it keep an audit trail?",
    "How is this different from an AI code review tool?",
]

def norm(text):
    text = re.sub(r"<[^>]*>", "", text)
    return re.sub(r"\s+", " ", html.unescape(text)).strip()

sec = re.search(r'<section\b[^>]*\bid="questions"[^>]*>.*?</section>', page, re.S)
visible = {}
if sec:
    for item in re.findall(r'<div class="faq__item">(.*?)\n        </div>', sec.group(0), re.S):
        q = re.search(r'<span class="faq__qtext">(.*?)</span>', item, re.S)
        a = re.search(r'<p class="faq__atext">(.*?)</p>', item, re.S)
        if q and a:
            visible[norm(q.group(1))] = norm(a.group(1))
ld = {}
for block in re.findall(r'<script type="application/ld\+json">(.*?)</script>', page, re.S):
    data = json.loads(block)
    if data.get("@type") == "FAQPage":
        ld = {e["name"]: norm(e["acceptedAnswer"]["text"]) for e in data["mainEntity"]}

ref, rows = None, []
for n, line in enumerate(open(map_path, encoding="utf-8").read().splitlines(), 1):
    if not line.strip() or line.startswith("#"):
        continue
    cols = line.split("\t")
    if cols[0] == "ref" and len(cols) == 2:
        ref = cols[1]
        continue
    if len(cols) != 4 or not all(c.strip() for c in cols):
        errors.append(f"mapping line {n}: expected 4 non-empty columns")
        continue
    rows.append((n, *cols))
if not ref:
    errors.append("mapping: no ref line")

for q in REQUIRED:
    if not any(r[1] == q for r in rows):
        errors.append(f"no claims mapping for '{q}'")
for n, q, claim, path, text in rows:
    if q not in visible:
        errors.append(f"mapping line {n}: question not on the page: '{q}'")
    elif claim not in visible[q]:
        errors.append(f"mapping line {n}: claim not in the page answer: '{claim}'")
    if q not in ld:
        errors.append(f"mapping line {n}: question not in the FAQPage JSON-LD: '{q}'")
    elif claim not in ld[q]:
        errors.append(f"mapping line {n}: claim not in the JSON-LD answer: '{claim}'")

if repo and ref:
    cache = {}
    if subprocess.run(["git", "-C", repo, "rev-parse", "--verify", "-q", ref + "^{commit}"],
                      capture_output=True).returncode != 0:
        errors.append(f"source: ref {ref} not found in {repo}")
    else:
        for n, q, claim, path, text in rows:
            if path not in cache:
                r = subprocess.run(["git", "-C", repo, "show", f"{ref}:{path}"], capture_output=True, text=True)
                cache[path] = r.stdout if r.returncode == 0 else None
            if cache[path] is None:
                errors.append(f"mapping line {n}: {path} does not exist at {ref}")
            elif text not in cache[path]:
                errors.append(f"mapping line {n}: {path} at {ref} does not hold '{text}'")
    print(f"  source checks ran against {ref}")
else:
    print("  skip  source checks (set APEXYARD_REPO to a framework clone)")

for e in errors:
    print("  FAIL  " + e)
print(f"faq claims: {len(rows)} row(s), {len(errors)} problem(s)")
sys.exit(1 if errors else 0)
PY
}

fail=0
check "$root/index.html" "$map" || fail=1

# Negative self-test: a claim that the page does not hold must fail.
sed 's/names the commit it reviewed/names no commit/' "$map" > "$tmp/bad.tsv"
if APEXYARD_REPO='' check "$root/index.html" "$tmp/bad.tsv" > "$tmp/neg.log" 2>&1; then
  echo "  FAIL  negative self-test: a changed claim was accepted"
  fail=1
else
  echo "  PASS  negative self-test: a changed claim fails"
fi

exit "$fail"
