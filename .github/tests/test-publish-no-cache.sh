#!/usr/bin/env bash
#
# Guard for #228: publish-no-cache.sh sends each top-level page, stylesheet
# and script with Cache-Control: no-cache and the right content type, skips
# the files a deploy must not publish, and both deploy workflows call it.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
script="$root/.github/scripts/publish-no-cache.sh"
fail=0
pass() { printf 'PASS  %s\n' "$1"; }
fail_msg() { printf 'FAIL  %s\n' "$1"; fail=1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/site/img"
log="$tmp/aws.log"
cat > "$tmp/bin/aws" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$log"
EOF
chmod +x "$tmp/bin/aws"

for f in index.html site.css app.js previews.html staging-only.js install.html; do
  : > "$tmp/site/$f"
done
: > "$tmp/site/img/logo.png"
: > "$tmp/site/notes.md"

PATH="$tmp/bin:$PATH" bash "$script" "$tmp/site" test-bucket previews.html staging-only.js >/dev/null

check() {
  if grep -Fq -- "$2" "$log"; then pass "$1"; else fail_msg "$1"; fi
}
check_absent() {
  if grep -Fq -- "$2" "$log"; then fail_msg "$1"; else pass "$1"; fi
}

check "index.html sent as text/html with no-cache" "s3://test-bucket/index.html --only-show-errors --content-type text/html; charset=utf-8 --cache-control no-cache"
check "site.css sent as text/css with no-cache" "s3://test-bucket/site.css --only-show-errors --content-type text/css; charset=utf-8 --cache-control no-cache"
check "app.js sent as text/javascript with no-cache" "s3://test-bucket/app.js --only-show-errors --content-type text/javascript; charset=utf-8 --cache-control no-cache"
check_absent "skipped previews.html" "previews.html"
check_absent "skipped staging-only.js" "staging-only.js"
check_absent "install.html keeps its own upload" "install.html"
check_absent "images are not touched" "logo.png"
check_absent "markdown is not touched" "notes.md"

lines=$(wc -l < "$log" | tr -d ' ')
if [ "$lines" = "3" ]; then pass "exactly three files sent"; else fail_msg "expected 3 uploads, got $lines"; fi

# The workflow text holds literal "$..." strings, so single quotes are meant.
# shellcheck disable=SC2016
if grep -Fq 'publish-no-cache.sh "$RUNNER_TEMP/site" "$BUCKET"' "$root/.github/workflows/deploy-staging-v2.yml"; then
  pass "staging deploy calls the script"
else
  fail_msg "staging deploy does not call the script"
fi
# shellcheck disable=SC2016
if grep -Fq 'publish-no-cache.sh "$RUNNER_TEMP/published" "$BUCKET_PROD" previews.html staging-only.js' "$root/.github/workflows/deploy-aws.yml"; then
  pass "production deploy calls the script and skips the staging-only files"
else
  fail_msg "production deploy does not call the script with the skips"
fi

exit "$fail"
