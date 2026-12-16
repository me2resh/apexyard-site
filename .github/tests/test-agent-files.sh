#!/usr/bin/env bash
#
# #298: llms.txt and llms-full.txt list no page that the feature flags turn
# off.
#
# The agent files are filtered by apply-features.sh with the same
# SITE_FEATURES list that removes the paid pages and the Build page. This
# test builds the public tree for several flag sets, in the same way as the
# deploy workflows, and checks the two agent files in each tree:
#   - each https://apexyard.ai/ URL points to a file in the public tree;
#   - each /docs/<slug> URL names a slug in docs-site/content-map.mjs;
#   - in a free-framework tree (buildpage, gate, readiness, pricing and
#     cockpit all off, as on production), no line names "Build" as a
#     product. The Build page is off, so the name has no page to point to.
# A negative self-test adds a URL for a page that is off and expects a fail.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

build_tree() { # <src> <out> <features>
  bash "$root/.github/scripts/apply-features.sh" "$1" "$2.featured" "$3" >/dev/null &&
    bash "$root/.github/scripts/public-tree.sh" "$2.featured" "$2" previews.html staging-only.js install >/dev/null
}

check_tree() { # <tree> <features>
  python3 -I - "$1" "$2" "$root/docs-site/content-map.mjs" <<'PY'
import re
import sys
from pathlib import Path

tree, features, content_map = Path(sys.argv[1]), set(filter(None, sys.argv[2].split(','))), sys.argv[3]
slugs = set(re.findall(r"slug:\s*'([^']+)'", open(content_map, encoding='utf-8').read()))
errors = []

def published(path):
    path = path.split('#')[0].split('?')[0].rstrip('.,;:').strip('/')
    if path == '':
        return (tree / 'index.html').is_file()
    if path == 'docs':
        return True
    if path.startswith('docs/'):
        slug = path[len('docs/'):]
        slug = slug[:-3] if slug.endswith('.md') else slug
        return slug in slugs
    return any((tree / name).is_file() for name in (path, path + '.html', path + '/index.html'))

for name in ('llms.txt', 'llms-full.txt'):
    text = (tree / name).read_text(encoding='utf-8')
    for url in sorted(set(re.findall(r'https://apexyard\.ai(/[^\s)<>\]"]*)?', text))):
        if not published(url or '/'):
            errors.append('%s lists https://apexyard.ai%s, which is not published' % (name, url))
    if not features & {'buildpage', 'gate', 'readiness', 'pricing', 'cockpit'}:
        for n, line in enumerate(text.splitlines(), 1):
            if re.search(r'\bBuild\b', line):
                errors.append('%s line %d names Build while the Build page is off: %s' % (name, n, line.strip()[:80]))

label = sys.argv[2] or '(none)'
for e in errors:
    print('  FAIL  [%s] %s' % (label, e))
if not errors:
    print('  ok    [%s] the agent files list only published pages' % label)
sys.exit(1 if errors else 0)
PY
}

fail=0
for flags in build build,buildpage,gate,readiness,pricing,cockpit,upcoming build,gate,readiness ''; do
  out="$tmp/tree-${flags//,/-}"
  if ! build_tree "$root" "$out" "$flags"; then
    echo "  FAIL  [$flags] the tree builds"; fail=1; continue
  fi
  check_tree "$out" "$flags" || fail=1
done

# Negative self-test: a Build page link outside its buildpage region must fail.
mkdir -p "$tmp/neg-src"
cp -R "$root"/. "$tmp/neg-src/" 2>/dev/null
rm -rf "$tmp/neg-src/.git"
printf '\n- [Build](https://apexyard.ai/build): the open-source framework\n' >> "$tmp/neg-src/llms.txt"
if build_tree "$tmp/neg-src" "$tmp/neg" build && check_tree "$tmp/neg" build >/dev/null; then
  echo "  FAIL  self-test: a link to a page that is off passes the check"; fail=1
else
  echo "  ok    self-test: a link to a page that is off fails the check"
fi

exit "$fail"
