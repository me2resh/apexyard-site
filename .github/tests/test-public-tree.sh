#!/usr/bin/env bash
#
# #258, ported from staging's #236 (TM-I1, G6, G10b). The live deploy
# publishes only the public site files.
#
# Checks:
#   - public-tree.sh keeps the pages, assets, manifests and AGENTS.md;
#   - it leaves out .claude/, .githooks/, .github/, CLAUDE.md, README.md,
#     *.md.gen, the internal docs/ folder and the OG render tooling;
#   - it writes each *.md.gen at its clean .md name;
#   - every local asset that a published page or stylesheet names is in the
#     tree, so the allowlist does not break a page;
#   - every bucket sync in deploy-aws.yml syncs a public-tree.sh output.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
wf="$root/.github/workflows"
script="$root/.github/scripts/public-tree.sh"
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/public-tree.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# The public tree, as deploy-aws.yml builds it for production.
"$script" "$root" "$tmp/prod" >/dev/null

absent()  { [ ! -e "$1/$2" ]; }
present() { [ -f "$1/$2" ]; }

tree=prod
out="$tmp/$tree"
{
  for path in .claude .githooks .github .git CLAUDE.md README.md docs docs-site \
    netlify.toml _headers _redirects \
    og/render.js og/render.sh og/templates og/README.md install.source \
    .lycheeignore .gitignore og/package.json; do
    assert "$tree: no $path" absent "$out" "$path"
  done
  no_gen() { [ -z "$(find "$1" -name '*.md.gen' -print -quit)" ]; }
  assert "$tree: no *.md.gen file" no_gen "$out"
  no_hidden() { [ -z "$(find "$1" -mindepth 1 -name '.*' -print -quit)" ]; }
  assert "$tree: no hidden file or folder" no_hidden "$out"
  no_links() { [ -z "$(find "$1" -type l -print -quit)" ]; }
  assert "$tree: no symbolic link" no_links "$out"
  for path in index.html privacy.html 404.html how-it-works.html skills.html \
    architecture.html game.html copy-for-ai.js nav-toggle.js AGENTS.md skill.md \
    llms.txt llms-full.txt robots.txt sitemap.xml agent-permissions.json \
    favicon.ico favicon.svg apple-touch-icon.png brand/apexyard-avatar-512.png \
    og/index.png apexdock/index.html fonts/archivo-latin.woff2 \
    fonts/ibm-plex-mono-latin-500-normal.woff2 \
    index.md skills.md architecture.md how-it-works.md; do
    assert "$tree: keeps $path" present "$out" "$path"
  done
}

# The clean .md file holds the .md.gen text.
same_alternate() { cmp -s "$root/index.md.gen" "$tmp/prod/index.md"; }
assert "index.md holds the index.md.gen text" same_alternate

# Each top-level page of the repo is in the tree.
every_page() {
  local f name miss=""
  for f in "$root"/*.html; do
    name=$(basename "$f")
    [ -f "$tmp/prod/$name" ] || miss="$miss $name"
  done
  [ -z "$miss" ] || { echo "    missing:$miss"; return 1; }
}
assert "prod tree keeps every page" every_page

# A fixture with tooling files that the real repo may add later.
fx="$tmp/fixture"
mkdir -p "$fx/.claude/skills/verify" "$fx/.githooks" "$fx/img/.cache" "$fx/notes" "$fx/og/templates"
printf 'x' > "$fx/index.html"
printf 'x' > "$fx/.claude/skills/verify/SKILL.md"
printf 'x' > "$fx/.githooks/pre-commit"
printf 'x' > "$fx/CLAUDE.md"
printf 'x' > "$fx/notes/plan.md"
printf 'x' > "$fx/secret.env"
printf 'x' > "$fx/img/a.png"
printf 'x' > "$fx/img/.cache/b"
printf 'x' > "$fx/og/templates/card.html"
printf 'x' > "$fx/og/card.png"
ln -s ../index.html "$fx/img/link.html"
"$script" "$fx" "$tmp/fx-out" >/dev/null
for path in .claude .githooks CLAUDE.md notes secret.env img/.cache og/templates img/link.html; do
  assert "fixture: no $path" absent "$tmp/fx-out" "$path"
done
assert "fixture: keeps index.html" present "$tmp/fx-out" index.html
assert "fixture: keeps img/a.png"  present "$tmp/fx-out" img/a.png
assert "fixture: keeps og/card.png" present "$tmp/fx-out" og/card.png

refuses_existing() { ! "$script" "$fx" "$tmp/fx-out" >/dev/null 2>&1; }
assert "refuses an out-dir that exists" refuses_existing
refuses_nested_drop() { ! "$script" "$fx" "$tmp/fx-out2" img/a.png >/dev/null 2>&1; }
assert "refuses a drop name with a slash" refuses_nested_drop

# Every local asset that a page or stylesheet names is in the tree. /docs is
# a separate sub-build, and extensionless paths are clean page URLs.
assets_resolve() {
  python3 -I - "$1" <<'PY'
import os, re, sys
out = sys.argv[1]
ATTR = re.compile(r'(?:src|href|srcset|content)="([^"]+)"')
CSS = re.compile(r'url\((["\']?)(/[^)"\']+)\1\)')
missing = set()
def check(path, origin):
    path = path.split('#')[0].split('?')[0]
    if not path.startswith('/') or path.startswith('//') or path.startswith('/docs'):
        return
    if '.' not in os.path.basename(path):
        return
    if not os.path.isfile(os.path.join(out, path.lstrip('/'))):
        missing.add(f'{origin}: {path}')
for base, _, files in os.walk(out):
    for name in files:
        full = os.path.join(base, name)
        rel = os.path.relpath(full, out)
        if name.endswith('.html'):
            text = open(full, encoding='utf-8').read()
            for value in ATTR.findall(text):
                for part in value.split(','):
                    check(part.strip().split(' ')[0], rel)
        elif name.endswith('.css'):
            for _, path in CSS.findall(open(full, encoding='utf-8').read()):
                check(path, rel)
for m in sorted(missing):
    print('    missing ' + m)
sys.exit(1 if missing else 0)
PY
}
assert "prod: every local asset that a page names is published" assets_resolve "$tmp/prod"

# Every bucket sync of the site reads a public-tree.sh output.
syncs_public() {
  local f="$1" dir="$2"
  grep -q "public-tree.sh" "$f" || return 1
  local lines
  # shellcheck disable=SC2016 # the workflow text holds a literal $out
  lines=$(grep -vE '^\s*#' "$f" | grep -E 'aws s3 sync ' | grep -vF '$out/docs')
  [ -n "$lines" ] || return 1
  ! grep -vqF "aws s3 sync $dir" <<<"$lines"
}
# shellcheck disable=SC2016 # the workflow text holds literal $RUNNER_TEMP
assert "deploy-aws.yml syncs the public tree" syncs_public "$wf/deploy-aws.yml" '"$RUNNER_TEMP/published"'

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
