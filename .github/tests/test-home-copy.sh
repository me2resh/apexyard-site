#!/usr/bin/env bash
#
# #302: copy parity for the home page.
# A redesign changes the layout and the look, not the words. This test builds
# index.html with apply-features.sh for three flag sets (all off, build only,
# all on) and reads the text of the built page as a set of text blocks. Each
# set must equal the saved set in fixtures/home-copy.json, which holds the
# home page text from origin/staging before the A-evolve rebuild.
#
# - A text block is the text inside one block element (a paragraph, a
#   heading, a list item, a button, a label and so on), with the white space
#   collapsed. Inline tags (a, span, strong, code, b) do not split a block.
#   Script, style and SVG content is not page text.
# - LAYOUT_ONLY lists text that the layout may add. It is empty: the new
#   design adds no words.
# - Named checks cover the brief form, the rollout link and the footer link.
#
# HOME_COPY_REF=<git ref> compares with index.html at that ref instead of the
# fixture. HOME_COPY_WRITE=1 writes the fixture from HOME_COPY_REF. Use both
# only for a planned copy change, and review the fixture diff.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
fixture="$root/.github/tests/fixtures/home-copy.json"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sets=('' 'build' 'build,buildpage,gate,readiness,pricing,cockpit,upcoming')

build_home() { # <src-index> <flags> <out-dir>
  mkdir -p "$3/src/.github/scripts"
  cp "$root/.github/scripts/apply-features.sh" "$3/src/.github/scripts/"
  cp "$1" "$3/src/index.html"
  "$3/src/.github/scripts/apply-features.sh" "$3/src" "$3/out" "$2" >/dev/null
}

blocks_of() { # <built index.html> -> JSON list of text blocks
  python3 -I - "$1" <<'PY'
import html, json, re, sys
from html.parser import HTMLParser

BLOCK = set('''address article aside blockquote body br button dd details dialog div dl dt
fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 header hr label legend li main
nav ol option p pre section summary table tbody td tfoot th thead tr ul'''.split())
SKIP = {'script', 'style', 'svg', 'template', 'head', 'title'}

class Blocks(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.out, self.buf, self.skip = [], [], 0
    def flush(self):
        text = ' '.join(''.join(self.buf).split())
        if text:
            self.out.append(text)
        self.buf = []
    def handle_starttag(self, tag, attrs):
        if tag in SKIP:
            self.skip += 1
        elif tag in BLOCK and not self.skip:
            self.flush()
    def handle_startendtag(self, tag, attrs):
        if tag in BLOCK and not self.skip:
            self.flush()
    def handle_endtag(self, tag):
        if tag in SKIP:
            self.skip = max(0, self.skip - 1)
        elif tag in BLOCK and not self.skip:
            self.flush()
    def handle_data(self, data):
        if not self.skip:
            self.buf.append(data)

page = open(sys.argv[1], encoding='utf-8').read()
page = re.sub(r'<!--.*?-->', '', page, flags=re.S)
p = Blocks()
p.feed(page)
p.close()
p.flush()
print(json.dumps(sorted(set(p.out)), ensure_ascii=False))
PY
}

baseline_for() { # <flags> -> JSON list
  if [ -n "${HOME_COPY_REF:-}" ]; then
    git -C "$root" show "$HOME_COPY_REF:index.html" > "$tmp/ref-index.html" || return 1
    rm -rf "$tmp/ref"
    build_home "$tmp/ref-index.html" "$1" "$tmp/ref" || return 1
    blocks_of "$tmp/ref/out/index.html"
  else
    python3 -I -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1]))[sys.argv[2] or "none"], ensure_ascii=False))' "$fixture" "$1"
  fi
}

compare() { # <page> <flags> -> prints the result, returns 1 on a difference
  local page="$1" flags="$2" now base
  rm -rf "$tmp/now"
  build_home "$page" "$flags" "$tmp/now" || return 1
  now=$(blocks_of "$tmp/now/out/index.html") || return 1
  base=$(baseline_for "$flags") || return 1
  python3 -I - "$now" "$base" "${flags:-none}" <<'PY'
import json, sys
now, base, label = set(json.loads(sys.argv[1])), set(json.loads(sys.argv[2])), sys.argv[3]
LAYOUT_ONLY = set()  # The A-evolve layout adds no words (#302).
# The one copy change that the owner approved on 12 Dec 2026 (#302): the line
# above the h1 is the MIT line from the chosen design, in place of the old line.
APPROVED_ADDED = {'Free, open-source framework · MIT licence'}
APPROVED_REMOVED = {'Named approval for agent-written code'}
if not APPROVED_ADDED <= now:
    print('    approved line missing: ' + ', '.join(sorted(APPROVED_ADDED - now)))
    sys.exit(1)
missing = sorted(base - now - APPROVED_REMOVED)
added = sorted(now - base - LAYOUT_ONLY - APPROVED_ADDED)
for t in missing:
    print('    missing: ' + t[:140])
for t in added:
    print('    new:     ' + t[:140])
print(f'  {label}: {len(now)} blocks now, {len(base)} in the baseline, {len(missing)} missing, {len(added)} new')
sys.exit(1 if missing or added else 0)
PY
}

if [ "${HOME_COPY_WRITE:-}" = "1" ]; then
  [ -n "${HOME_COPY_REF:-}" ] || { echo "HOME_COPY_WRITE needs HOME_COPY_REF"; exit 1; }
  mkdir -p "$(dirname "$fixture")"
  {
    echo '{'
    n=0
    for flags in "${sets[@]}"; do
      [ "$n" -gt 0 ] && echo ','
      printf '"%s": %s' "${flags:-none}" "$(baseline_for "$flags")"
      n=$((n + 1))
    done
    echo
    echo '}'
  } | python3 -I -c 'import json,sys; print(json.dumps(json.load(sys.stdin), ensure_ascii=False, indent=1))' > "$fixture"
  echo "wrote $fixture from $HOME_COPY_REF"
  exit 0
fi

pass=0
fail=0
ok() { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }

[ -n "${HOME_COPY_REF:-}" ] || [ -f "$fixture" ] || { echo "no fixture: $fixture"; exit 1; }

for flags in "${sets[@]}"; do
  if compare "$root/index.html" "$flags"; then
    ok "the home text equals the baseline (flags: ${flags:-none})"
  else
    bad "the home text differs from the baseline (flags: ${flags:-none})"
  fi
done

# Named checks on the source page.
home="$root/index.html"
has() { grep -Fq -- "$1" "$home"; }
brief_items() {
  local n=0 lead
  for lead in 'How a change ships.' 'Questions leaders ask.' 'What your team gets.' 'What adoption takes.' 'Help rolling it out.'; do
    has "<strong>$lead</strong>" && n=$((n + 1))
  done
  [ "$n" -eq 5 ]
}
if has 'The ApexYard brief for your team</h2>' && brief_items && has 'id="brief-email" name="email"' &&
   has 'name="website" tabindex="-1"' && has 'Send me updates' && has 'data-brief-submit>Email me the brief</button>' &&
   has '<p class="brief__promise">You get one email with the link.'; then
  ok "the brief form keeps its title, five items, fields, button and consent text"
else
  bad "the brief form lost a part"
fi
if has '<p class="brief__help" data-brief-help hidden><a href="#" data-brief-help-link>Get help with a rollout</a></p>'; then
  ok "the thank-you state keeps the Get help with a rollout link"
else
  bad "the rollout link changed"
fi
if has '<a href="https://apexscript.com" target="_blank" rel="noopener">What ApexScript offers ↗</a>'; then
  ok "the footer keeps What ApexScript offers ↗ to https://apexscript.com"
else
  bad "the footer ApexScript link changed"
fi
if has '<a href="/agentic-sdlc">Agent SDLC</a>' && ! has 'Delivery phases</a>' \
   && has '<a href="/agentic-sdlc">See each phase of the Agent SDLC in ApexYard, and how each phase changes when agents do the work.</a>'; then
  ok "links to /agentic-sdlc use the Agent SDLC name"
else
  bad "a link to /agentic-sdlc lost the Agent SDLC name"
fi

# Negative self-tests: a lost sentence and a new sentence must both fail.
sed 's|<strong>Help rolling it out.</strong> What ApexScript offers teams that want a review or a guided rollout.||' "$home" > "$tmp/lost.html"
if compare "$tmp/lost.html" build >/dev/null; then bad "self-test: a lost sentence passed"; else ok "self-test: a lost sentence fails"; fi
sed 's|<p class="hero__sub hero-crew__lede">|<p class="hero__sub hero-crew__lede">Ship faster. |' "$home" > "$tmp/new.html"
if compare "$tmp/new.html" build >/dev/null; then bad "self-test: a new sentence passed"; else ok "self-test: a new sentence fails"; fi

printf '\nhome copy: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
