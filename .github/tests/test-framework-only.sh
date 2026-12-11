#!/usr/bin/env bash
# #204: with only the free flag on (SITE_FEATURES=build, the production value),
# the public site presents the open-source framework alone. With every flag on,
# the paid copy and the Build page return. Offline.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
"$root/.github/scripts/apply-features.sh" "$root" "$tmp/free" build >/dev/null
"$root/.github/scripts/apply-features.sh" "$root" "$tmp/all" build,buildpage,gate,readiness,pricing,cockpit,upcoming >/dev/null
python3 -I - "$tmp/free" "$tmp/all" "$root" <<'PY'
import html, re, sys
from pathlib import Path
free, full, src = (Path(a) for a in sys.argv[1:4])
def visible(path):
    text = re.sub(r'<(script|style)\b.*?</\1>', '', path.read_text(), flags=re.S)
    return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', text)))
home, home_all = (free / 'index.html').read_text(), (full / 'index.html').read_text()
text, text_all = visible(free / 'index.html'), visible(full / 'index.html')
def check(name, ok):
    print(('  ok    ' if ok else '  FAIL  ') + name)
    if not ok: check.bad += 1
check.bad = 0
# Naming
check('main button says Install ApexYard', 'Install ApexYard' in text and 'Install Build' not in text)
check('home page never says Build as a product (free flag)', not re.search(r'\bBuild\b', text))
check('home page never says Build as a product (all flags: install heading)', 'Install Build' not in text_all)
check('Free to use replaces Always free', 'ApexYard is open source under the MIT licence and free to use.' in text and 'Always free' not in text)
# Build page behind its own flag
check('Build page is not published with the free flag', not (free / 'build.html').exists())
check('Build page is published with the buildpage flag', (full / 'build.html').exists())
links = [p.name for p in free.rglob('*') if p.is_file() and p.suffix in {'.html', '.txt', '.md', '.xml', '.gen'} and re.search(r'(?:href="|\]\(|https://apexyard\.ai)/build(?![a-z0-9-])', p.read_text())]
check('no page links to /build with the free flag: ' + ','.join(links), not links)
check('nav and footer link to /build with every flag', 'href="/build"' in home_all)
# Stats
check('the building-itself row is gone (free)', not re.search(r'building itself|Counted on|\b699\b|\b289\b|\b334\b', text))
check('the building-itself row is gone (all flags)', not re.search(r'building itself|Counted on|\b699\b|\b289\b|\b334\b', text_all))
check('roles, skills, agents and hooks stay', all(re.search(r'\b' + n + r'\b', text) for n in ('roles', 'skills', 'agents', 'hooks')))
check('stars and forks badges share one row', len(re.findall(r'<div class="proof__repo">(?:(?!</div>).)*stars(?:(?!</div>).)*forks', home, re.S)) == 1)
css = (src / 'product.css').read_text()
check('the badge row has a gap', re.search(r'\.proof__repo \{[^}]*gap:', css) is not None)
# #236: the empty slots stay off production (free flag) and return with `upcoming`.
check('no customer story slot with the free flag', 'quote-slot' not in home and 'A slot for a customer story' not in text)
check('three empty customer slots marked Preview with every flag', home_all.count('class="quote-slot"') >= 3 and home_all.count('mock__tag">Preview') >= 3 and not re.search(r'<figure class="quote-slot">(?:(?!</figure>).)*<blockquote', home_all, re.S))
check('approved testimonials appear with both feature sets', all('id="testimonials"' in page and '<figcaption>Mostafa, Founding Engineer</figcaption>' in page for page in (home, home_all)))
check('the slots are public, not staging-only', 'data-staging-only' not in home)
# Hero
check('the free-checks hint is hidden (free)', 'class="hero__hint"' not in home)
check('the hosted parts are paid line is hidden (free)', 'The hosted parts are paid' not in text)
# Keel
keel = [p.name for p in free.rglob('*') if p.is_file() and p.suffix in {'.html', '.txt', '.md', '.gen'} and p.name != 'previews.html' and p.relative_to(free).parts[0] not in ('docs', 'apexdock') and re.search(r'\bKeel\b', visible(p) if p.suffix == '.html' else p.read_text())]
check('no visible Keel with the free flag: ' + ','.join(keel), not keel)
check('Keel returns with every flag', re.search(r'\bKeel\b', text_all) is not None)
# Moving line marker
js = (src / 'site.js').read_text()
read = js[js.index('function readTarget'):js.index('function paint')]
check('the marker travels the whole line with scroll progress', 'function markerLen' in js and 'ANCHOR' not in js and 'markerLen(' in read)
# One site footer on every page, in every flag state. The old production footer is gone.
for label, tree in (('free', free), ('all flags', full)):
    pages = [p for p in tree.rglob('*.html') if p.relative_to(tree).parts[0] not in ('docs', 'apexdock')]
    old = [p.name for p in pages if 'zero dependencies' in p.read_text() or 'legacy-legal' in p.read_text()]
    check('no page holds the old footer (' + label + '): ' + ','.join(old), not old)
    bad = [p.name + ':' + str(p.read_text().count('<footer')) for p in pages if p.read_text().count('<footer') != 1 and p.name not in ('game.html', 'architecture.html')]
    check('every page has exactly one footer (' + label + '): ' + ','.join(bad), not bad)
sys_exit = 1 if check.bad else 0
print('framework-only: %d problem(s)' % check.bad)
sys.exit(sys_exit)
PY
