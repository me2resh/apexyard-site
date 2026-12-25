#!/usr/bin/env bash
#
# #236 (G7). The built skill.md has whole list items, and its outcome count
# matches the outcomes that the feature filter leaves.
#
# Checks, for the production flags, for all flags and for no flags:
#   - no line that continues a list item follows a blank line or a heading;
#   - no paragraph starts with a lower-case word (a cut sentence);
#   - the word before "main outcomes" equals the number of items in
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
m = re.search(r'(\w+) main outcomes:\n\n((?:(?:- |  ).*\n)+)', text)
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

# #346: an argument form on the skills pages agrees with the argument hint at
# the pinned release. A shorter form is allowed. A wrong one is not.
args_check() {
  python3 -I - "$root" "${APEXYARD_REPO:-}" <<'PY'
import html, re, subprocess, sys
root, repo = sys.argv[1], sys.argv[2]
hints, ref, errors = {}, None, []
for line in open(f'{root}/.github/evidence/skill-args.tsv', encoding='utf-8'):
    cells = line.rstrip('\n').split('\t')
    if line.startswith('#') or not line.strip():
        continue
    if cells[0] == 'ref':
        ref = cells[1]
    else:
        hints[cells[0]] = (cells[1], cells[2])

def outside_brackets(text):
    while True:
        shorter = re.sub(r'\[[^\[\]]*\]', ' ', text)
        if shorter == text:
            return text.strip()
        text = shorter

def alternatives(text):
    parts, depth, last = [], 0, 0
    for i, c in enumerate(text):
        depth += c in '[<'
        depth -= c in ']>'
        if c == '|' and depth == 0:
            parts.append(text[last:i])
            last = i + 1
    return parts + [text[last:]]

flags = lambda text: set(re.findall(r'(?<![\w-])--?[a-z][a-z-]*', text))

forms = []
page = open(f'{root}/skills.html', encoding='utf-8').read()
for m in re.finditer(r'class="skill__name">/([a-z0-9-]+)</code>(?:\s*<code class="skill__args">([^<]*)</code>)?', page):
    forms.append(('skills.html', m[1], html.unescape(m[2] or '')))
for m in re.finditer(r'`/([a-z0-9-]+)(?: ([^`]*))?`', open(f'{root}/skills.md.gen', encoding='utf-8').read()):
    forms.append(('skills.md.gen', m[1], m[2] or ''))
if len(forms) < 100:
    errors.append(f'found only {len(forms)} skill forms')
read = sum(1 for where, _, args in forms if where == 'skills.html' and args)
shown = page.count('class="skill__args"')
if read != shown:
    errors.append(f'skills.html shows {shown} argument forms, the test reads {read}')
for where, name, args in forms:
    if not args:
        continue
    at = f'{where}: /{name} {args}'
    if name not in hints:
        errors.append(f'{at}: no such skill in the evidence file')
        continue
    hint = hints[name][0]
    required = all(outside_brackets(part) for part in alternatives(hint))
    if not hint:
        errors.append(f'{at}: the skill takes no argument')
        continue
    if flags(args) - flags(hint):
        errors.append(f'{at}: flag not in the hint {hint}')
    if '<' in outside_brackets(args) and not required:
        errors.append(f'{at}: shows a required argument, the hint has none: {hint}')
    if required and not outside_brackets(args) and re.search(r'\[[^-\]]', args):
        errors.append(f'{at}: shows as optional what is required: {hint}')

if repo:
    for name, (hint, source) in hints.items():
        text = subprocess.run(['git', '-C', repo, 'show', f'{ref}:.claude/skills/{name}/SKILL.md'],
                              capture_output=True, text=True, check=True).stdout
        head = text.split('\n---', 1)[0]
        m = re.search(r'^argument-hint:[ \t]*(.*)$', head, re.M)
        actual = (m[1].strip() if m else '').strip('"')
        if source == 'hint' and actual != hint:
            errors.append(f'{name}: the hint at {ref} is {actual!r}')
        if source == 'body' and (actual or any(f not in text for f in flags(hint))):
            errors.append(f'{name}: the body row does not agree with {ref}')
for e in errors:
    print('    ' + e)
sys.exit(1 if errors else 0)
PY
}
if args_check; then ok "skill argument forms agree with the pinned release"; else bad "skill argument forms agree with the pinned release"; fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
