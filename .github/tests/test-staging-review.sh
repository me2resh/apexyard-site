#!/usr/bin/env bash
#
# #137. Staging review guards: copy, Keel, stats, previews, architecture
# redirect, overlay-free pricing tokens, and docs changelog size.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
prod="$root/.github/workflows/deploy-aws.yml"
staging="$root/.github/workflows/deploy-staging-v2.yml"
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }

holds() { printf '%s' "$1" | grep -Fq -- "$2"; }
lacks() { ! printf '%s' "$1" | grep -Fq -- "$2"; }
file_lacks() { ! grep -Fq -- "$2" "$1"; }

# Public pages, Markdown/text alternates, and all docs-site sources.
public_files() {
  find "$root" \( -type d \( -name .git -o -name node_modules \
    -o -path "$root/.github" -o -path "$root/docs/agdr" \) -prune \) -o \
    \( -type f \( -name '*.html' -o -name '*.md' -o -name '*.txt' \
    -o -name '*.md.gen' -o -path "$root/docs-site/*" \) -print \)
}

none_hold() { # <needle>
  local needle="$1" f hits=""
  while IFS= read -r f; do
    if grep -Fq -- "$needle" "$f"; then
      hits="$hits ${f#"$root"/}"
    fi
  done < <(public_files)
  [ -z "$hits" ] || { echo "    found in:$hits"; return 1; }
}

assert "no public file holds Every change starts from a ticket" \
  none_hold 'Every change starts from a ticket'
assert "no public file holds brew install jq" \
  none_hold 'brew install jq'

# Strong code-access claims overstate what the GitHub App permissions imply.
no_strong_code_claims() {
  local f hits=""
  while IFS= read -r f; do
    if grep -Eiq -- "cannot read your code|never reads your code|never sees your code|sees your code|can't read your code|doesn't read your code|does not read your code|cannot open" "$f"; then
      hits="$hits ${f#"$root"/}"
    fi
  done < <(public_files)
  [ -z "$hits" ] || { echo "    found in:$hits"; return 1; }
}
assert "public files omit strong code-access claims" no_strong_code_claims

for page in index.html index.md.gen; do
  assert "$page omits counted framework release wording" \
    file_lacks "$root/$page" 'Counted in the framework release'
  assert "$page omits framework release version" \
    file_lacks "$root/$page" 'framework release v'
done

# --- 3. Install block ---
qs=$(awk '/id="quickstart"/,/<\/section>/' "$root/index.html")
assert "quickstart omits works-with list" \
  lacks "$qs" 'Claude Code, Codex, Cursor, OpenCode, Pi and omp'
assert "quickstart holds brew install me2resh/tap/apexyard" \
  holds "$qs" 'brew install me2resh/tap/apexyard'
assert "quickstart holds npx create-apexyard command" \
  holds "$qs" 'npx create-apexyard'
assert "quickstart omits You need git." \
  lacks "$qs" 'You need git.'
assert "quickstart holds no git clone" lacks "$qs" 'git clone'
assert "quickstart holds no Fork " lacks "$qs" 'Fork '

assert "index.md.gen omits install details" \
  file_lacks "$root/index.md.gen" 'Then open the new folder'
assert "index.md.gen holds brew install me2resh/tap/apexyard" \
  grep -Fq 'brew install me2resh/tap/apexyard' "$root/index.md.gen"
assert "index.md.gen holds npx create-apexyard command" \
  grep -Fq 'npx create-apexyard' "$root/index.md.gen"
assert "index.md.gen holds no git clone" file_lacks "$root/index.md.gen" 'git clone'

assert "content-map holds brew install me2resh/tap/apexyard" \
  grep -Fq 'brew install me2resh/tap/apexyard' "$root/docs-site/content-map.mjs"
assert "content-map holds npx create-apexyard command" \
  grep -Fq 'npx create-apexyard' "$root/docs-site/content-map.mjs"

# --- 4. Keel component ---
keel_pages=(index.html build.html gate.html readiness.html creators.html)
keel_sentences=(
  'Every API endpoint checks who is calling.'
  'A rule your team adds to its handbook, marked blocking.'
  'Before an agent writes code, it loads your rules. It writes each new endpoint with an auth check.'
  'Rex, the review agent, checks each pull request against the rule. A blocking rule that fails stops the merge.'
  'When a person finds a miss in review, /codify-rule turns the comment into a draft rule. You approve it before it is saved.'
)
pause_btn='<button type="button" class="keel__pause" aria-pressed="false" hidden>'

for page in "${keel_pages[@]}"; do
  assert "$page holds data-keel" grep -Fq 'data-keel' "$root/$page"
  assert "$page holds keel pause button" grep -Fq "$pause_btn" "$root/$page"
  assert "$page loads /keel-loop.js" grep -Fq '/keel-loop.js' "$root/$page"
  for s in "${keel_sentences[@]}"; do
    assert "$page holds keel sentence: ${s:0:40}..." grep -Fq "$s" "$root/$page"
  done
done

assert "build.html has data-keel-highlight=build" \
  grep -Fq 'data-keel-highlight="build"' "$root/build.html"
assert "gate.html has data-keel-highlight=gate" \
  grep -Fq 'data-keel-highlight="gate"' "$root/gate.html"
assert "readiness.html has data-keel-highlight=readiness" \
  grep -Fq 'data-keel-highlight="readiness"' "$root/readiness.html"

assert "keel-loop.js holds prefers-reduced-motion: reduce" \
  grep -Fq 'prefers-reduced-motion: reduce' "$root/keel-loop.js"
assert "keel-loop.js holds aria-pressed" \
  grep -Fq 'aria-pressed' "$root/keel-loop.js"

keel_css_reduce() {
  python3 - "$root/product.css" <<'PY'
import re, sys
css = open(sys.argv[1], encoding="utf-8").read()
for m in re.finditer(
    r"@media\s*\(prefers-reduced-motion:\s*reduce\)\s*\{([^{}]*(?:\{[^{}]*\}[^{}]*)*)\}",
    css,
):
    if ".keel" in m.group(0):
        sys.exit(0)
sys.exit(1)
PY
}
assert "product.css reduced-motion block names .keel" keel_css_reduce

no_rule_map_refs() {
  # Exclude this test file: it names the string under test.
  ! grep -rFq --exclude-dir=.git --exclude-dir=node_modules \
    --exclude='test-staging-review.sh' 'rule-map.js' "$root"
}
assert "no file references rule-map.js" no_rule_map_refs
assert "rule-map.js does not exist" test ! -e "$root/rule-map.js"

# --- 5. No sample metrics ---
no_sample() {
  local f="$1" needle
  for needle in '00%' '0.0 h' 'proof__sample' '>Sample<'; do
    if grep -Fq -- "$needle" "$f"; then
      echo "    $needle in ${f#"$root"/}"
      return 1
    fi
  done
}
assert "index.html holds no sample metrics" no_sample "$root/index.html"
assert "index.md.gen holds no sample metrics" no_sample "$root/index.md.gen"
# #204: the customer story slots are empty, each marked Preview. No quote is invented.
slots_preview() { [ "$(grep -c 'class="quote-slot"' "$root/index.html")" -ge 3 ]; }
assert "index.html holds several empty customer story slots marked Preview" slots_preview
# #260: every quote on the page is an approved testimonial. A quote outside
# the rendered testimonials block, or more quotes than data entries, fails.
quotes_from_data() {
  python3 -I - "$root/index.html" "$root/data/testimonials.json" <<'PY'
import json, re, sys
html = open(sys.argv[1], encoding='utf-8').read()
entries = json.load(open(sys.argv[2], encoding='utf-8'))
m = re.search(r'<!-- BEGIN testimonials -->(.*?)<!-- END testimonials -->', html, re.S)
inside = m.group(1) if m else ''
outside = html.replace(inside, '') if m else html
sys.exit(0 if '<blockquote' not in outside and inside.count('<blockquote') == len(entries) else 1)
PY
}
assert "every quote on the home page comes from the testimonials data" quotes_from_data
# #236: the slots sit behind the upcoming flag, so the production build has none.
slots_flagged() { grep -Fq '<div data-feature="upcoming" class="quotes"' "$root/index.html"; }
assert "the story slots sit behind the upcoming flag" slots_flagged
slots_off_in_production() {
  local out
  out=$(mktemp -d "${TMPDIR:-/tmp}/slots.XXXXXX")
  "$root/.github/scripts/apply-features.sh" "$root" "$out/site" build >/dev/null || { rm -rf "$out"; return 1; }
  ! grep -Eq 'quote-slot|A slot for a customer story' "$out/site/index.html"
  local rc=$?
  rm -rf "$out"
  return $rc
}
assert "the production build shows no story slot" slots_off_in_production

# --- 6. Review page ---
assert "previews.html exists" test -f "$root/previews.html"
assert "previews.html holds robots noindex, nofollow" \
  grep -Fq '<meta name="robots" content="noindex, nofollow">' "$root/previews.html"
assert "previews.html has no rel=canonical" \
  file_lacks "$root/previews.html" 'rel="canonical"'

assert "sitemap.xml does not name previews" file_lacks "$root/sitemap.xml" 'previews'
assert "llms.txt does not name previews" file_lacks "$root/llms.txt" 'previews'
assert "llms-full.txt does not name previews" file_lacks "$root/llms-full.txt" 'previews'

no_previews_href() {
  local f hits=""
  for f in "$root"/*.html; do
    [ "$(basename "$f")" = "previews.html" ] && continue
    if grep -Fq 'href="/previews' "$f"; then
      hits="$hits $(basename "$f")"
    fi
  done
  [ -z "$hits" ] || { echo "    found in:$hits"; return 1; }
}
assert "no other root html links /previews" no_previews_href

prod_job() {
  awk '
    $0 == "  deploy-production:" { on = 1; next }
    on && /^  [a-z][a-z0-9_-]*:$/ { exit }
    on
  ' "$prod"
}

# #236: production uploads the public-tree.sh folder. Run the exact
# public-tree.sh step of deploy-production on a production-flag build, and
# check that the folder holds neither staging-only file. The job text is read
# into a variable first: a `grep -q` at the end of a pipe exits early, and
# under pipefail the broken pipe upstream fails the check on Linux.
# shellcheck disable=SC2016 # the patterns match literal $ names in the workflow
prod_tree_lacks() { # <file>...
  local job line tmp rc=0 f
  job=$(prod_job | grep -vE '^\s*#')
  line=$(grep -E 'run: \.github/scripts/public-tree\.sh "\$RUNNER_TEMP/featured" "\$RUNNER_TEMP/published"' <<<"$job")
  [ "$(grep -c . <<<"$line")" -eq 1 ] || { echo "    deploy-production has no single public-tree.sh step"; return 1; }
  grep -Fq 'aws s3 sync "$RUNNER_TEMP/published" "s3://${BUCKET_PROD}"' <<<"$job" || { echo "    deploy-production does not sync the public tree"; return 1; }
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/prod-tree.XXXXXX")
  "$root/.github/scripts/apply-features.sh" "$root" "$tmp/featured" build >/dev/null || rc=1
  if [ "$rc" -eq 0 ]; then
    (cd "$root" && export RUNNER_TEMP="$tmp" && eval "${line#*run: }") >/dev/null || rc=1
  fi
  [ -f "$tmp/published/index.html" ] || rc=1
  for f in "$@"; do
    if [ -e "$tmp/published/$f" ]; then echo "    production tree holds $f"; rc=1; fi
  done
  rm -rf "$tmp"
  return "$rc"
}

assert "the production public tree holds no previews.html" \
  prod_tree_lacks previews.html
assert "the production public tree holds no staging-only.js" \
  prod_tree_lacks staging-only.js

assert "staging deploy has no exclude for previews.html" \
  file_lacks "$staging" '--exclude "previews.html"'
assert "staging deploy has no exclude for staging-only.js" \
  file_lacks "$staging" '--exclude "staging-only.js"'

# --- 7. Architecture redirect ---
arch_refresh() {
  grep -Fq 'http-equiv="refresh"' "$root/architecture.html" \
    && grep -Fq 'url=/docs/quickstart/architecture' "$root/architecture.html"
}
assert "architecture.html holds refresh to docs architecture" arch_refresh
assert "architecture.html holds canonical to docs architecture" \
  grep -Fq '<link rel="canonical" href="https://apexyard.ai/docs/quickstart/architecture">' "$root/architecture.html"
assert "sitemap.xml has no /architecture URL" \
  file_lacks "$root/sitemap.xml" 'https://apexyard.ai/architecture<'
assert "content-map has slug quickstart/architecture" \
  grep -Fq "slug: 'quickstart/architecture'" "$root/docs-site/content-map.mjs"

arch_text_clean() {
  python3 - "$root/docs-site/content-map.mjs" <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(
    r"slug:\s*'quickstart/architecture',\s*title: 'Architecture',\s*description: 'What runs[\s\S]*?text:\s*\[([\s\S]*?)\],",
    text,
)
if not m:
    print("    architecture text block not found")
    sys.exit(1)
body = m.group(1)
# #160: the hosted check App holds four permissions, checked on 10 Nov 2026.
missing = [w for w in ("Checks: write", "Members: read", "Metadata: read", "Pull requests: read", "10 November 2026") if w not in body]
if missing:
    print("    missing: " + ", ".join(missing))
    sys.exit(1)
sys.exit(0)
PY
}
assert "architecture text lists the four App permissions and the check date" arch_text_clean

# --- 9. Copy checks ---
assert "gate.html holds agent does not review it" \
  grep -Fq 'The agent that writes a change does not review it.' "$root/gate.html"
assert "gate.html says the gate needs the approval" \
  grep -Fq 'The gate needs that approval before the merge.' "$root/gate.html"

plans_line='Build is free and open source. Every paid plan includes Build, Gate and Readiness. Plans differ by repositories, seats and evidence retention.'
for page in build.html gate.html readiness.html; do
  assert "$page holds Build is free plans line" python3 -I -c '
import re, sys
text = open(sys.argv[1]).read()
text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
text = re.sub(r"<[^>]*>", "", text)
assert sys.argv[2] in " ".join(text.split())
' "$root/$page" "$plans_line"
  assert "$page links /pricing" grep -Fq 'href="/pricing"' "$root/$page"
done

assert "build.html holds Install Build" grep -Fq 'Install Build' "$root/build.html"
assert "build.html holds Open source. MIT. Always free." \
  grep -Fq 'Open source. MIT. Always free.' "$root/build.html"
assert "build.html holds By default, that is the merge." \
  grep -Fq 'By default, that is the merge.' "$root/build.html"
assert "build.html holds Lean" grep -Fq 'Lean' "$root/build.html"
assert "build.html holds Standard" grep -Fq 'Standard' "$root/build.html"
assert "build.html holds Heavy" grep -Fq 'Heavy' "$root/build.html"
assert "build.html holds /handover" grep -Fq '/handover' "$root/build.html"
assert "build.html holds /scaffold" grep -Fq '/scaffold' "$root/build.html"

banned_free() {
  local f hits=""
  for f in "$root"/*.html; do
    [ "$(basename "$f")" = "game.html" ] && continue
    if grep -Eiq -- 'for[[:space:]]+free\b' "$f"; then
      hits="$hits $(basename "$f"):for free"
    fi
    if grep -Fq -- 'Each step has a person who signs it off' "$f"; then
      hits="$hits $(basename "$f"):person-signs"
    fi
    if grep -Fq -- 'A developer writes the rule. A second developer approves it.' "$f"; then
      hits="$hits $(basename "$f"):developer-writes"
    fi
  done
  [ -z "$hits" ] || { echo "    found in:$hits"; return 1; }
}
assert "no root html (except game) holds banned free/sign-off copy" banned_free

assert "pricing.html holds id=plans" grep -Fq 'id="plans"' "$root/pricing.html"
two_tables() {
  local n
  n=$(grep -c '<table' "$root/pricing.html")
  [ "$n" -eq 1 ]
}
assert "pricing.html holds one table (the fine-print table is gone, #160)" two_tables
assert "pricing.html evidence_export carries its label (#160)" \
  grep -Fq 'data-cap="evidence_export"' "$root/pricing.html"
assert "pricing.html kb_mcp carries its label (#160)" \
  grep -Fq 'data-cap="kb_mcp"' "$root/pricing.html"


no_old_tokens() {
  local f hits="" t
  for f in "$root"/*.html; do
    for t in COCKPIT_PLAN_NAME COCKPIT_PRICE COCKPIT_POINT_3 \
        READINESS_SCHEDULE_NAME READINESS_SCHEDULE_PRICE READINESS_SCHEDULE_POINT_3; do
      if grep -Fq -- "$t" "$f"; then
        hits="$hits $(basename "$f"):$t"
      fi
    done
  done
  [ -z "$hits" ] || { echo "    found in:$hits"; return 1; }
}
assert "no root html holds removed cockpit/schedule tokens" no_old_tokens

# --- 10. Docs changelog ---
changelog_releases_five() {
  awk "/id: 'changelog'/,/^  },/" "$root/docs-site/content-map.mjs" | grep -Fq 'releases: 5'
}
assert "content-map changelog has releases: 5" changelog_releases_five
assert "astro.config.mjs holds All releases" \
  grep -Fq 'All releases' "$root/docs-site/astro.config.mjs"
assert "astro.config.mjs holds github releases URL" \
  grep -Fq 'https://github.com/me2resh/apexyard/releases' "$root/docs-site/astro.config.mjs"

echo
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
