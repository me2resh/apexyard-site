#!/usr/bin/env bash
#
# Copy only the public site files into a new deploy tree (#236).
#
# WHY THIS EXISTS
# The deploys used to sync the whole checkout with a list of excludes. A new
# tooling file then reached the bucket unless someone added an exclude. The
# 2 Dec 2026 audits found CLAUDE.md, .claude/, .githooks/ and the raw
# *.md.gen files on the deploy path (TM-I1, G10b). This script copies an
# allowlist instead. A file that is not on the list stays off the site.
#
# The script writes each markdown alternate (foo.md.gen) at its clean name
# (foo.md). The sync uploads foo.md, and its --delete removes an old
# foo.md.gen key from the bucket.
#
# AGENTS.md stays public: it is the entry point for visiting coding agents
# (skill.md links it, GEO check G6). The repository is public, so the file
# shows nothing new.
#
# Usage: public-tree.sh <src-dir> <out-dir> [<top-level-file-to-drop> ...]
#   <src-dir>  the filtered site (apply-features.sh output, or the overlay).
#   <out-dir>  a new folder. The script fails if it exists.
#   <top-level-file-to-drop>  a top-level file that this deploy must not
#              publish, for example previews.html on production.
#
# Allowlist:
#   top-level *.html, *.css, *.js and *.md.gen (as *.md);
#   the top-level files in FILES below;
#   the folders in DIRS below, without hidden entries;
#   .well-known/security.txt (RFC 9116; the only hidden file that ships);
#   og/*.png (the social cards; not the render tooling).
# Symbolic links are never copied.

set -euo pipefail

src=${1:?usage: public-tree.sh <src-dir> <out-dir> [<file-to-drop> ...]}
out=${2:?usage: public-tree.sh <src-dir> <out-dir> [<file-to-drop> ...]}
shift 2

FILES="robots.txt sitemap.xml llms.txt llms-full.txt skill.md creator-brief.md
AGENTS.md agent-permissions.json favicon.ico favicon.svg apple-touch-icon.png
install"
DIRS="fonts img brand reports"

[ -d "$src" ] || { echo "public-tree: no source folder: $src" >&2; exit 2; }
[ ! -e "$out" ] || { echo "public-tree: out-dir already exists; use a new folder" >&2; exit 2; }
for name in "$@"; do
  case "$name" in
    */* | .* | '') echo "public-tree: drop names a top-level file only: '$name'" >&2; exit 2 ;;
  esac
done

mkdir -p "$out"
dropped() {
  local name
  for name in "${@:2}"; do [ "$1" = "$name" ] && return 0; done
  return 1
}

copied=0
copy_file() { # <src-path> <out-name>
  [ -f "$1" ] && [ ! -L "$1" ] || return 0
  cp -p "$1" "$out/$2"
  copied=$((copied + 1))
}

shopt -s nullglob
for f in "$src"/*.html "$src"/*.css "$src"/*.js; do
  name=$(basename "$f")
  dropped "$name" "$@" && continue
  copy_file "$f" "$name"
done
for f in "$src"/*.md.gen; do
  name=$(basename "${f%.gen}")
  dropped "$name" "$@" && continue
  copy_file "$f" "$name"
done
for name in $FILES; do
  dropped "$name" "$@" && continue
  copy_file "$src/$name" "$name"
done

for dir in $DIRS; do
  [ -d "$src/$dir" ] && [ ! -L "$src/$dir" ] || continue
  while IFS= read -r -d '' f; do
    rel=${f#"$src"/}
    mkdir -p "$out/$(dirname "$rel")"
    copy_file "$f" "$rel"
  done < <(find "$src/$dir" -type f ! -path '*/.*' -print0)
done

# RFC 9116 security.txt. The DIRS loop skips hidden entries, so name it here.
if [ -f "$src/.well-known/security.txt" ]; then
  mkdir -p "$out/.well-known"
  copy_file "$src/.well-known/security.txt" ".well-known/security.txt"
fi

if [ -d "$src/og" ] && [ ! -L "$src/og" ]; then
  mkdir -p "$out/og"
  for f in "$src"/og/*.png; do copy_file "$f" "og/$(basename "$f")"; done
fi

echo "public-tree: copied ${copied} public files"
