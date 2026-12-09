#!/usr/bin/env bash
#
# #236 (G7). The built skill.md has whole list items, and its outcome count
# matches the outcomes that the feature filter leaves.
#
# Checks, for the production flags, for all flags and for no flags:
#   - no line that continues a list item follows a blank line or a heading;
#   - no paragraph starts with a lower-case word (a cut sentence);
#   - the word before "load-bearing outcomes" equals the number of items in
#     that list;
#   - no heading is empty.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass=0
fail=0
ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/skill-manifest.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

check() {
  python3 -I - "$1" <<'PY'
import re, sys
lines = open(sys.argv[1], encoding='utf-8').read().split('\n')
errors = []
in_quote = False
for i, line in enumerate(lines):
    prev = lines[i - 1] if i else ''
    if line.startswith('  ') and line.strip() and not line.lstrip().startswith('-'):
        if not prev.strip() or prev.startswith('#'):
            errors.append(f'line {i + 1}: list text with no item: {line.strip()[:50]}')
    if line[:1].islower() and (not prev.strip() or prev.startswith('#')):
        errors.append(f'line {i + 1}: paragraph starts mid-sentence: {line[:50]}')
    if line.startswith('## '):
        rest = [l for l in lines[i + 1:] if l.strip()]
        if not rest or rest[0].startswith('## '):
            errors.append(f'line {i + 1}: empty section {line}')
text = '\n'.join(lines)
m = re.search(r'(\w+) load-bearing outcomes:\n\n((?:(?:- |  ).*\n)+)', text)
words = {'One': 1, 'Two': 2, 'Three': 3, 'Four': 4}
if not m:
    errors.append('no outcome list')
else:
    items = len(re.findall(r'^- ', m[2], re.M))
    if words.get(m[1]) != items:
        errors.append(f'says {m[1]} outcomes, lists {items}')
for e in errors:
    print('    ' + e)
sys.exit(1 if errors else 0)
PY
}

for flags in build build,buildpage,gate,readiness,pricing,cockpit,upcoming ''; do
  out="$tmp/out-${flags:-none}"
  "$root/.github/scripts/apply-features.sh" "$root" "$out" "$flags" >/dev/null
  if check "$out/skill.md"; then ok "skill.md is whole with flags '${flags:-none}'"; else bad "skill.md is whole with flags '${flags:-none}'"; fi
done

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
