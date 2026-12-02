#!/usr/bin/env bash
#
# Mail domain guard. apexyard.ai has no MX record, so it cannot receive mail.
# Every place where a person writes to us uses hello@apexscript.com.
#   1. No tracked page, markdown alternate or llms file has the old address
#      or the old obfuscated domain.
#   2. The deploy output of apply-features.sh has neither, with every flag
#      on and with every flag off.
#   3. Each obfuscated mail link points at apexscript.com.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
old='mailto:hello@apexyard\.ai|hello@apexyard\.ai|data-d="apexyard\.ai"'
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }

# --- 1. Source files ---
no_old_in_source() {
  local hits
  hits=$(git -C "$root" grep -l -I -E "$old" -- '*.html' '*.md.gen' '*.md' '*.txt' '*.xml' '*.js' 'docs-site/**' ':!.github/**')
  [ -z "$hits" ] || { echo "    old mail domain in: $hits"; return 1; }
}
assert "no page, markdown alternate, llms file or script has the old mail domain" no_old_in_source

# --- 2. Deploy output ---
no_old_in_output() {
  local flags="$1" out hits
  out="$tmp/out-${flags:-none}"
  "$root/.github/scripts/apply-features.sh" "$root" "$out" "$flags" >/dev/null || { echo "    apply-features.sh failed"; return 1; }
  hits=$(grep -rlI -E "$old" "$out" --include='*.html' --include='*.md' --include='*.gen' --include='*.txt' --include='*.xml' --include='*.js')
  [ -z "$hits" ] || { echo "    old mail domain in: $hits"; return 1; }
}
assert "the apply-features.sh output has no old mail domain (all flags)" \
  no_old_in_output 'build,buildpage,gate,readiness,pricing,cockpit'
assert "the apply-features.sh output has no old mail domain (no flags)" no_old_in_output ''

# --- 3. Each obfuscated mail link ---
mail_links_use_apexscript() {
  python3 -I - "$root" <<'PY'
import re, subprocess, sys
root = sys.argv[1]
files = subprocess.run(["git", "-C", root, "ls-files", "*.html"], capture_output=True, text=True, check=True).stdout.split()
tag = re.compile(r"<a\b([^>]*\bclass=\"[^\"]*\bmailto-cta\b[^\"]*\"[^>]*)>", re.I)
bad, seen = [], 0
for name in files:
    text = open(f"{root}/{name}", encoding="utf-8").read()
    for attrs in tag.findall(text):
        seen += 1
        if 'data-u="hello"' not in attrs or 'data-d="apexscript.com"' not in attrs:
            bad.append(name)
if seen < 10:
    print(f"    only {seen} mail links found")
    sys.exit(1)
if bad:
    print("    mail link not on apexscript.com in: " + ", ".join(sorted(set(bad))))
    sys.exit(1)
PY
}
assert "every obfuscated mail link writes to hello@apexscript.com" mail_links_use_apexscript

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
