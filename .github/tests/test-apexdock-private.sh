#!/usr/bin/env bash
#
# #299. ApexDock is served from private storage, not from the production
# bucket. Every sync that targets the root of the production bucket and uses
# --delete must exclude apexdock/*. Without the exclude, the sync removes
# files that the private path put in the bucket.
# A sync to a sub-folder (for example docs) cannot reach apexdock/.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
wf=${WORKFLOW_DIR:-$root/.github/workflows}
pass=0
fail=0
checked=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }

# Print each production-root sync as one line: <file>:<line>|<joined command>.
list_syncs() {
  local f
  for f in "$wf"/*.yml; do
    awk -v file="$(basename "$f")" '
      function flush() { if (cmd != "") print file ":" start "|" cmd; cmd = "" }
      /^[[:space:]]*#/ { next }
      collecting && (/^[[:space:]]*$/ || /^[[:space:]]*-[[:space:]]name:/) { flush(); collecting = 0 }
      /aws s3 sync/ { flush(); collecting = 1; start = NR }
      collecting { cmd = cmd " " $0 }
      END { flush() }
    ' "$f"
  done
}

while IFS= read -r entry; do
  [ -n "$entry" ] || continue
  where=${entry%%|*}
  cmd=${entry#*|}
  # Only the root of the production bucket. Skip other buckets and sub-folders.
  printf '%s\n' "$cmd" | grep -Eq 's3://\$\{BUCKET_PROD\}"( |$)' || continue
  printf '%s\n' "$cmd" | grep -Eq -- '--delete' || continue
  checked=$((checked + 1))
  if printf '%s\n' "$cmd" | grep -Fq -- '--exclude "apexdock/*"'; then
    ok "$where excludes apexdock/*"
  else
    bad "$where uses --delete on the production bucket without --exclude \"apexdock/*\""
  fi
done < <(list_syncs)

if [ "$checked" -eq 0 ]; then bad "found no production-root sync with --delete"; fi

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
