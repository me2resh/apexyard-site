#!/usr/bin/env bash
#
# Guard for #248: each mapped claim on a comparison page is in its FAQ answer.
# .github/evidence/compare-claims.tsv ties each claim to a framework file and
# a string that the file holds at a pinned release.
#
# Offline checks (always):
#   - each row names a page that exists, a question that is a visible <h3> on
#     that page and in its FAQPage JSON-LD, and a claim that is in both answers.
# Source checks (with APEXYARD_REPO set to a framework clone):
#   - the pinned ref exists, and each source file holds its source text there.
#
# A negative self-test changes one claim and expects a failure.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
map="$root/.github/evidence/compare-claims.tsv"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

check() { # <site root> <mapping file>
  python3 -I - "$1" "$2" "${APEXYARD_REPO:-}" <<'PY'
import html, json, os, re, subprocess, sys
site, map_path, repo = sys.argv[1:4]
errors, pages = [], {}

def norm(text):
    text = re.sub(r"<[^>]*>", "", text)
    return re.sub(r"\s+", " ", html.unescape(text)).strip()

def load(name):
    if name in pages:
        return pages[name]
    path = os.path.join(site, name)
    if not os.path.isfile(path):
        pages[name] = None
        return None
    page = open(path, encoding="utf-8").read()
    visible = {norm(q): norm(a) for q, a in
               re.findall(r"<h3[^>]*>(.*?)</h3>\s*<p[^>]*>(.*?)</p>", page, re.S)}
    ld = {}
    for block in re.findall(r'<script type="application/ld\+json">(.*?)</script>', page, re.S):
        data = json.loads(block)
        if data.get("@type") == "FAQPage":
            ld = {e["name"]: norm(e["acceptedAnswer"]["text"]) for e in data["mainEntity"]}
    pages[name] = (visible, ld)
    return pages[name]

ref, rows = None, []
for n, line in enumerate(open(map_path, encoding="utf-8").read().splitlines(), 1):
    if not line.strip() or line.startswith("#"):
        continue
    cols = line.split("\t")
    if cols[0] == "ref" and len(cols) == 2:
        ref = cols[1]
        continue
    if len(cols) != 5 or not all(c.strip() for c in cols):
        errors.append(f"mapping line {n}: expected 5 non-empty columns")
        continue
    rows.append((n, *cols))
if not ref:
    errors.append("mapping: no ref line")
if not rows:
    errors.append("mapping: no claim rows")

for n, name, q, claim, path, text in rows:
    loaded = load(name)
    if loaded is None:
        errors.append(f"mapping line {n}: page not found: {name}")
        continue
    visible, ld = loaded
    if q not in visible:
        errors.append(f"mapping line {n}: question not on {name}: '{q}'")
    elif claim not in visible[q]:
        errors.append(f"mapping line {n}: claim not in the {name} answer: '{claim}'")
    if q not in ld:
        errors.append(f"mapping line {n}: question not in the {name} FAQPage JSON-LD: '{q}'")
    elif claim not in ld[q]:
        errors.append(f"mapping line {n}: claim not in the {name} JSON-LD answer: '{claim}'")

if repo and ref:
    cache = {}
    if subprocess.run(["git", "-C", repo, "rev-parse", "--verify", "-q", ref + "^{commit}"],
                      capture_output=True).returncode != 0:
        errors.append(f"source: ref {ref} not found in {repo}")
    else:
        for n, name, q, claim, path, text in rows:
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
print(f"compare claims: {len(rows)} row(s), {len(errors)} problem(s)")
sys.exit(1 if errors else 0)
PY
}

fail=0
check "$root" "$map" || fail=1

# Negative self-test: a claim that the page does not hold must fail.
sed 's/keeps the ticket in your tracker/keeps the ticket and plan in the repository/' "$map" > "$tmp/bad.tsv"
if APEXYARD_REPO='' check "$root" "$tmp/bad.tsv" > "$tmp/neg.log" 2>&1; then
  echo "  FAIL  negative self-test: a changed claim was accepted"
  fail=1
else
  echo "  PASS  negative self-test: a changed claim fails"
fi

exit "$fail"
