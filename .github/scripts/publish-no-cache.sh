#!/usr/bin/env bash
#
# Upload the top-level pages, stylesheets and scripts again with
# "Cache-Control: no-cache" (#228).
#
# WHY THIS EXISTS
# The deploy syncs the site to S3 with no Cache-Control header. A browser then
# guesses how long to keep each file from its Last-Modified date. After a
# deploy, a new page can load with an old stylesheet. On 2 Dec 2026 the owner
# saw the staging hero with no star-button and no hero-link styles for that
# reason. "no-cache" lets the browser keep a copy but makes it check with the
# server before each use. An unchanged file comes back as 304 with no body.
#
# The script runs after the sync on every deploy, so unchanged files also get
# the header. Images, fonts and other assets are not changed.
#
# Usage: publish-no-cache.sh <site-dir> <bucket> [<file-name-to-skip> ...]
#   <file-name-to-skip>: a top-level file that this deploy must not publish,
#   for example previews.html and staging-only.js on production.

set -euo pipefail

site=${1:?publish-no-cache: missing <site-dir>}
bucket=${2:?publish-no-cache: missing <bucket>}
shift 2

skip=" install.html $* "

shopt -s nullglob
count=0
for f in "$site"/*.html "$site"/*.css "$site"/*.js; do
  name=$(basename "$f")
  case "$skip" in *" $name "*) continue ;; esac
  case "$name" in
    *.html) type="text/html; charset=utf-8" ;;
    *.css) type="text/css; charset=utf-8" ;;
    *.js) type="text/javascript; charset=utf-8" ;;
  esac
  aws s3 cp "$f" "s3://${bucket}/${name}" \
    --only-show-errors \
    --content-type "$type" \
    --cache-control "no-cache"
  count=$((count + 1))
done
echo "publish-no-cache: ${count} files sent with Cache-Control: no-cache"
