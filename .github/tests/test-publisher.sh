#!/usr/bin/env bash
#
# #298: every page names one publisher, ApexScript Ltd, by one @id.
#
# Checks each top-level page and each apexdock page:
#   - each JSON-LD block parses;
#   - each "publisher" is {"@id": "https://apexscript.com/#organization"};
#   - a page with a publisher holds the Organization node for that @id, with
#     the name ApexScript, the legal name ApexScript Ltd and the url https://apexscript.com/;
#   - the ApexYard SoftwareApplication on the home page names me2resh as the creator (#337);
#   - no Organization node has a url on apexyard.ai, and none is named ApexYard.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

python3 -I - "$root" <<'PY'
import json
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
ORG_ID = 'https://apexscript.com/#organization'
errors = []
count = 0

def nodes(value):
    if isinstance(value, dict):
        yield value
        for v in value.values():
            yield from nodes(v)
    elif isinstance(value, list):
        for v in value:
            yield from nodes(v)

for page in sorted(root.glob('*.html')) + sorted((root / 'apexdock').rglob('*.html')):
    rel = page.relative_to(root).as_posix()
    blocks = []
    for raw in re.findall(r'<script type="application/ld\+json">(.*?)</script>', page.read_text(encoding='utf-8'), re.S):
        try:
            blocks.append(json.loads(raw))
        except ValueError as e:
            errors.append('%s: JSON-LD does not parse: %s' % (rel, e))
    all_nodes = [n for b in blocks for n in nodes(b)]
    publishers = [n['publisher'] for n in all_nodes if 'publisher' in n]
    for pub in publishers:
        count += 1
        if pub != {'@id': ORG_ID}:
            errors.append('%s: publisher is %s' % (rel, json.dumps(pub)))
    orgs = [n for n in all_nodes if n.get('@type') == 'Organization']
    if publishers and not any(o.get('@id') == ORG_ID and o.get('name') == 'ApexScript' and o.get('legalName') == 'ApexScript Ltd' and o.get('url') == 'https://apexscript.com/' for o in orgs):
        errors.append('%s: no Organization node for %s' % (rel, ORG_ID))
    if rel == 'index.html':
        apps = [n for n in all_nodes if n.get('@type') == 'SoftwareApplication' and n.get('name') == 'ApexYard']
        if [a.get('creator') for a in apps] != [{'@type': 'Person', 'name': 'me2resh', 'url': 'https://me2resh.com'}]:
            errors.append('%s: the ApexYard node does not name me2resh as the creator' % rel)
    for o in orgs:
        if 'apexyard.ai' in str(o.get('url', '')) or o.get('name') == 'ApexYard':
            errors.append('%s: Organization %s' % (rel, json.dumps(o)))

for e in errors:
    print('  FAIL  ' + e)
if not errors:
    print('  ok    %d publisher(s), all %s' % (count, ORG_ID))
sys.exit(1 if errors or count == 0 else 0)
PY
