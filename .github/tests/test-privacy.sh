#!/usr/bin/env bash
#
# #154. Privacy page guards: the page and its owner-fact placeholders, the
# footer and cookie-banner links to /privacy, the sitemap entry, and the
# handler that shows the cookie banner again.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
page="$root/privacy.html"
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }

file_has()   { grep -Fq -- "$2" "$1"; }
file_lacks() { ! grep -Fq -- "$2" "$1"; }

# Pages with a site footer. architecture.html is a redirect with no footer.
footer_pages() {
  local f
  for f in "$root"/*.html; do
    [ "$(basename "$f")" = "architecture.html" ] && continue
    printf '%s\n' "$f"
  done
  printf '%s\n' "$root/apexdock/index.html" "$root/apexdock/onboarding/index.html" \
    "$root/docs-site/src/components/Footer.astro"
}

# --- 1. The page ---
assert "privacy.html exists" test -f "$page"
assert "privacy.html holds canonical /privacy" \
  file_has "$page" '<link rel="canonical" href="https://apexyard.ai/privacy">'
assert "privacy.html holds og:url /privacy" \
  file_has "$page" '<meta property="og:url" content="https://apexyard.ai/privacy">'
assert "privacy.html holds the company-number placeholder" \
  file_has "$page" 'data-owner-fact="company-number"'
assert "privacy.html holds the registered-office placeholder" \
  file_has "$page" 'data-owner-fact="registered-office"'
assert "privacy.html names ApexScript Ltd" file_has "$page" 'ApexScript Ltd'
assert "privacy.html uses the obfuscated mail link" \
  file_has "$page" 'class="mailto-cta" data-u="hello" data-d="apexscript.com"'
assert "privacy.html links the ICO" file_has "$page" 'https://ico.org.uk'
assert "privacy.html states 12 months retention" file_has "$page" '12 months after our last contact'
assert "privacy.html has the reopen button" file_has "$page" 'data-consent-reopen'
assert "privacy.html has the consent banner" file_has "$page" 'id="consent"'
assert "privacy.html loads product.js" file_has "$page" '<script src="/product.js" defer></script>'
assert "privacy.html has no inline consent script" file_lacks "$page" "localStorage.removeItem"
assert "privacy.html does not name the booking company" file_lacks "$page" 'Cal.com'

# --- 2. Footers ---
# The footer markup only: the consent banner also links /privacy, so a
# whole-file match would pass with the footer link gone. Footer.astro is
# the docs footer itself.
footer_markup() { # <file>
  case "$1" in
    *.astro) cat "$1" ;;
    *) awk '/<footer/,/<\/footer>/' "$1" ;;
  esac
}

footers_link_privacy() {
  local f hits=""
  while IFS= read -r f; do
    footer_markup "$f" | grep -Fq 'href="/privacy"' || hits="$hits ${f#"$root"/}"
  done < <(footer_pages)
  [ -z "$hits" ] || { echo "    missing in:$hits"; return 1; }
}
assert "every footer links /privacy" footers_link_privacy

standards_links() {
  python3 -I - "$root" <<'PYTEST'
from html.parser import HTMLParser
from pathlib import Path
import subprocess
import sys

class Footers(HTMLParser):
    def __init__(self):
        super().__init__()
        self.footers = []
        self.current = None

    def handle_starttag(self, tag, attrs):
        if tag == 'footer':
            self.current = set()
            self.footers.append(self.current)
        elif tag == 'a' and self.current is not None:
            self.current.add(dict(attrs).get('href'))

    def handle_endtag(self, tag):
        if tag == 'footer':
            self.current = None

root = Path(sys.argv[1])
paths = subprocess.check_output(['git', 'ls-files', '--', '*.html'], cwd=root, text=True).splitlines()
paths.append('docs-site/src/components/Footer.astro')
required = {'https://agentsdlc.ai', 'https://orbitspec.dev', 'https://agdr.dev'}
errors = []
count = 0
for path in paths:
    parser = Footers()
    parser.feed((root / path).read_text())
    for links in parser.footers:
        count += 1
        missing = required - links
        if missing:
            errors.append(f'{path}: missing {", ".join(sorted(missing))}')
print(f'    {count} footers checked')
for error in errors:
    print('    ' + error)
sys.exit(1 if errors or not count else 0)
PYTEST
}
assert "every HTML and docs footer links the three open standards" standards_links

footers_have_placeholder() {
  local f hits=""
  while IFS= read -r f; do
    grep -Fq 'data-owner-fact="company-number"' "$f" || hits="$hits ${f#"$root"/}"
  done < <(footer_pages)
  [ -z "$hits" ] || { echo "    missing in:$hits"; return 1; }
}
assert "every footer marks the company number" footers_have_placeholder

no_to_follow() {
  local hits
  hits=$(grep -rlF --include='*.html' --include='*.astro' 'Company number: to follow' \
    "$root"/*.html "$root/apexdock" "$root/docs-site/src" 2>/dev/null || true)
  [ -z "$hits" ] || { echo "    found in: $hits"; return 1; }
}
assert "no page says Company number: to follow" no_to_follow

# --- 3. Cookie banners ---
banners_link_privacy() {
  local f hits="" n=0
  for f in "$root"/*.html; do
    grep -Fq 'id="consent"' "$f" || continue
    n=$((n + 1))
    awk '/id="consent"/,/consent__actions/' "$f" | grep -Fq '<a href="/privacy">Privacy</a>' \
      || hits="$hits $(basename "$f")"
  done
  [ "$n" -gt 0 ] || { echo "    no consent banner found"; return 1; }
  [ -z "$hits" ] || { echo "    missing in:$hits"; return 1; }
}
assert "every consent banner links /privacy" banners_link_privacy

no_google_policy() {
  local hits
  hits=$(grep -lF 'policies.google.com' "$root"/*.html "$root"/apexdock/*.html \
    "$root"/apexdock/onboarding/*.html 2>/dev/null || true)
  [ -z "$hits" ] || { echo "    found in: $hits"; return 1; }
}
assert "no page links policies.google.com" no_google_policy

# --- 4. Waitlist, sitemap, link check ---
assert "waitlist.html links /privacy" file_has "$root/waitlist.html" 'href="/privacy"'
assert "sitemap.xml holds /privacy" \
  file_has "$root/sitemap.xml" '<loc>https://apexyard.ai/privacy</loc>'
assert "link-check excludes the /privacy clean URL" \
  grep -Eq -- '--exclude "/\([a-z|-]*privacy[a-z|-]*\)' "$root/.github/workflows/link-check.yml"

# --- 5. Reopen handler ---
assert "product.js binds data-consent-reopen" \
  file_has "$root/product.js" "querySelectorAll('[data-consent-reopen]')"
assert "product.js clears ay-consent on reopen" \
  file_has "$root/product.js" 'localStorage.removeItem(KEY)'
assert "product.js sets analytics_storage denied on reopen" \
  file_has "$root/product.js" "analytics_storage: 'denied'"

# --- 6. Google tag only after Accept ---
gtag_block() { awk '/<!-- begin: gtag/,/<!-- end: gtag -->/' "$1"; }

loader_pages() {
  local f
  for f in "$root"/*.html; do
    grep -Fq '<!-- begin: gtag' "$f" && printf '%s\n' "$f"
  done
}

gtag_pages_have_loader() {
  local f hits="" n=0
  while IFS= read -r f; do
    n=$((n + 1))
    gtag_block "$f" | grep -Fq 'window.ayLoadAnalytics = function' || hits="$hits $(basename "$f")"
  done < <(loader_pages)
  [ "$n" -ge 13 ] || { echo "    only $n pages hold the gtag block"; return 1; }
  [ -z "$hits" ] || { echo "    missing in:$hits"; return 1; }
}
assert "every gtag block defines ayLoadAnalytics" gtag_pages_have_loader

no_static_gtag() {
  local hits
  hits=$(grep -lE '<script[^>]*src="https://www\.googletagmanager\.com' "$root"/*.html \
    "$root"/apexdock/*.html "$root"/apexdock/onboarding/*.html 2>/dev/null || true)
  [ -z "$hits" ] || { echo "    found in: $hits"; return 1; }
}
assert "no page loads gtag.js with a static script tag" no_static_gtag

gtag_blocks_identical() {
  local canon f hits=""
  canon=$(gtag_block "$page")
  [ -n "$canon" ] || { echo "    privacy.html has no gtag block"; return 1; }
  while IFS= read -r f; do
    [ "$(gtag_block "$f")" = "$canon" ] || hits="$hits $(basename "$f")"
  done < <(loader_pages)
  [ -z "$hits" ] || { echo "    differs in:$hits"; return 1; }
}
assert "the gtag block is identical on every page" gtag_blocks_identical

loader_waits_for_consent() {
  gtag_block "$page" | grep -Fq "if (localStorage.getItem('ay-consent') === 'granted') window.ayLoadAnalytics();"
}
assert "the gtag block loads the tag only for a stored Accept" loader_waits_for_consent

assert "product.js Accept calls the loader" \
  file_has "$root/product.js" 'window.ayLoadAnalytics();'
assert "product.js track() waits for the loaded tag" \
  file_has "$root/product.js" 'if (analyticsOn()) window.gtag('"'"'event'"'"', name);'
assert "waitlist.js sends waitlist_signup only after the tag loaded" \
  file_has "$root/waitlist.js" "if (window.ayAnalyticsLoaded === true && typeof window.gtag === 'function') window.gtag('event', 'waitlist_signup');"

inline_consent_uses_loader() {
  local f hits=""
  for f in "$root"/*.html; do
    grep -Fq "var KEY = 'ay-consent';" "$f" || continue
    grep -Fq 'window.ayLoadAnalytics();' "$f" || hits="$hits $(basename "$f")"
  done
  [ -z "$hits" ] || { echo "    missing in:$hits"; return 1; }
}
assert "inline consent scripts call the loader on Accept" inline_consent_uses_loader

# A loaded tag cannot be unloaded, so Decline and reopen set Google's
# disable flag. That stops the collect request when the page closes.
product_decline_disables() {
  grep -Fq "var GA_OFF = 'ga-disable-G-G3EMR3CB02';" "$root/product.js" \
    && grep -F -A3 "} else if (choice === 'denied') {" "$root/product.js" | grep -Fq 'window[GA_OFF] = true;'
}
assert "product.js sets ga-disable on Decline" product_decline_disables
assert "product.js sets ga-disable on reopen" \
  grep -Fq 'window[GA_OFF] = true;' "$root/product.js"
assert "product.js clears ga-disable on Accept" \
  grep -Fq 'window[GA_OFF] = false;' "$root/product.js"

inline_consent() { awk '/begin: consent/,/end: consent/' "$1" | sed -n '/<script>/,/<\/script>/p'; }
inline_consent_identical() {
  local f canon="" hits="" n=0
  for f in "$root"/*.html; do
    grep -Fq "var KEY = 'ay-consent';" "$f" || continue
    n=$((n + 1))
    inline_consent "$f" | grep -Fq "window['ga-disable-G-G3EMR3CB02'] = true;" \
      || hits="$hits $(basename "$f")"
    if [ -z "$canon" ]; then canon=$(inline_consent "$f")
    elif [ "$(inline_consent "$f")" != "$canon" ]; then hits="$hits $(basename "$f")(differs)"
    fi
  done
  [ "$n" -ge 3 ] || { echo "    only $n inline consent scripts"; return 1; }
  [ -z "$hits" ] || { echo "    problem in:$hits"; return 1; }
}
assert "inline consent scripts are identical and set ga-disable on Decline" inline_consent_identical

assert "privacy.html says the site sends nothing to Google before Accept" \
  file_has "$page" 'Before that, the site sends nothing to Google.'
assert "privacy.html has no cookieless-signal text" file_lacks "$page" 'signal'

# --- #216: a page that calls an outside service names it as a recipient ---
recipients() { awk '/id="recipients"/,/<\/ul>/' "$page"; }
github_recipient() {
  local r
  r=$(recipients)
  [[ "$r" == *'<strong>GitHub</strong>'* ]] && [[ "$r" == *'IP address'* ]] &&
    [[ "$r" == *'at most once an hour in each browser tab'* ]] && [[ "$r" == *'no cookie'* ]] &&
    [[ "$r" == *'href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement"'* ]]
}
if grep -Fq 'api.github.com' "$root/gh-stars.js" 2>/dev/null; then
  assert "privacy.html lists GitHub as a recipient of the star-count request" github_recipient
fi
assert "privacy.html lists the ay-gh-stars session key" file_has "$page" '<code>ay-gh-stars</code>'

# --- #346: the install event of the ApexYard tool ---
install_entry_complete() {
  local e
  e=$(awk '/id="item-install"/,/<\/article>/' "$page")
  [[ "$e" == *'a random install ID, the version of the tool, your operating system, your coding agent, and how you installed the tool'* ]] &&
    [[ "$e" == *'We do not store your IP address with them.'* ]] &&
    [[ "$e" == *'so our server log keeps your IP address'* ]] &&
    [[ "$e" == *'<dt>Lawful basis</dt>'* ]] &&
    [[ "$e" == *'The random ID and the daily totals have no end date.'* ]] &&
    [[ "$e" == *'90 days'* ]] &&
    [[ "$e" == *'<code>APEXYARD_TELEMETRY=0</code>'* ]] &&
    [[ "$e" == *'<code>DO_NOT_TRACK=1</code>'* ]]
}
assert "privacy.html has the install event entry" install_entry_complete
home_names_install_event() {
  local f
  for f in index.html index.md.gen llms-full.txt; do
    file_has "$root/$f" 'the tool sends one anonymous event' || { echo "    missing in: $f"; return 1; }
    file_lacks "$root/$f" 'sends nothing to ApexYard' || { echo "    old text in: $f"; return 1; }
  done
}
assert "the home page and its text copies name the install event" home_names_install_event

# --- #221: the brief request entry ---
brief_entry() { awk '/id="item-brief"/,/<\/article>/' "$page"; }
brief_entry_complete() {
  local e
  e=$(brief_entry)
  [[ "$e" == *'<h3 id="item-brief">Brief request</h3>'* ]] &&
    [[ "$e" == *'your email address, the page, the time and whether you opened the brief'* ]] &&
    [[ "$e" == *'We send you one email with the link.'* ]] &&
    [[ "$e" == *'If you do not open the brief, we may send one reminder about it.'* ]] &&
    [[ "$e" == *'only after a person at ApexScript Ltd approves it'* ]] &&
    [[ "$e" == *'A reminder holds no offers.'* ]] &&
    [[ "$e" == *'ApexMuster, keeps a one-way hash of your IP address for up to 2 hours'* ]] &&
    [[ "$e" != *'one hour'* ]] &&
    [[ "$e" == *'AWS stores the data in Ireland (eu-west-1), in the EU.'* ]] &&
    [[ "$e" != *'London'* ]] &&
    [[ "$e" == *'Information Commissioner'* ]] &&
    [[ "$e" == *'<dt>Why</dt>'* ]] &&
    [[ "$e" == *'<dt>How long</dt><dd>We delete request-only data after 12 months.'* ]] &&
    [[ "$e" == *'<dt>Lawful basis</dt><dd>Our legitimate interests in sending the brief that you asked for and at most one reminder about it.</dd>'* ]] &&
    [[ "$e" != *'nothing else'* ]]
}
assert "privacy.html has the brief request entry, with its lawful basis" brief_entry_complete

# --- #280: the hand-sent brief email (owner-approved wording, 10 Dec 2026) ---
brief_entry_names_hand_sent_email() {
  local e
  e=$(brief_entry)
  [[ "$e" == *'We send you one email with the link. For a short time after launch, a person at ApexScript Ltd sends this email from our company mailbox. Our email provider then also processes your email address.'* ]]
}
assert "privacy.html brief entry names the hand-sent email and the email provider" brief_entry_names_hand_sent_email
email_provider_recipient() {
  local r
  r=$(recipients)
  [[ "$r" == *'<li data-brief-item hidden><strong>Our email provider</strong>, which holds our company mailbox, while a person at ApexScript Ltd sends the brief email by hand.</li>'* ]]
}
assert "privacy.html lists the email provider as a recipient, hidden with the brief form" email_provider_recipient

# --- #221: the call bookings entry, after "Book a demo" was removed (#230) ---
calls_entry() { awk '/id="item-calls"/,/<\/article>/' "$page"; }
calls_entry_reworded() {
  local e
  e=$(calls_entry)
  [[ "$e" == *'<h3 id="item-calls">Call bookings</h3>'* ]] &&
    [[ "$e" == *'&ldquo;Book an assessment&rdquo;'* ]] &&
    [[ "$e" == *'&ldquo;Book a readiness call&rdquo;'* ]] &&
    [[ "$e" == *'<dt>Why</dt><dd>To arrange the call, and to reply to you.</dd>'* ]] &&
    [[ "$e" != *'demo'* && "$e" != *'Demo'* ]]
}
assert "privacy.html has the call bookings entry, with no demo" calls_entry_reworded
assert "privacy.html has no item-demo anchor" file_lacks "$page" 'item-demo'
# #268: production has no booking buttons, so the item carries the flags of
# the booking pages and the production build drops it.
assert "the call bookings article is labelled by its heading and flagged" file_has "$page" '<article class="legal__item" aria-labelledby="item-calls" data-feature="pricing readiness">'
# #268: the three meta descriptions name only the data flows that
# production has. Production has no waitlist and no brief form.
meta_names_production() {
  [ "$(grep -cF 'analytics after consent, server logs, retention and your rights.' "$page")" -eq 3 ] &&
    ! grep -Fq 'demo requests' "$page" && ! grep -Fq 'waitlist and brief requests' "$page"
}
assert "the three meta descriptions name only production data flows" meta_names_production

# --- #236 step 12: server logs (CloudFront access logs), for every visitor ---
logs_entry() { awk '/id="item-logs"/,/<\/article>/' "$page"; }
logs_entry_complete() {
  local e
  e=$(logs_entry)
  [[ "$e" == *'<h3 id="item-logs">Server logs</h3>'* ]] &&
    [[ "$e" == *'your IP address, the user agent of your browser, the page address with its query string, the referring page and the time'* ]] &&
    [[ "$e" == *'Ireland (eu-west-1)'* ]] &&
    [[ "$e" == *'<dt>Why</dt><dd>To keep the site secure and working, to investigate errors or abuse, and to count visits in totals.</dd>'* ]] &&
    [[ "$e" == *'<dt>Lawful basis</dt><dd>Our legitimate interests in a secure site that works, and in counting visits in totals.</dd>'* ]] &&
    [[ "$e" == *'<dt>How long</dt><dd>90 days. AWS then deletes each log automatically.</dd>'* ]]
}
assert "privacy.html has the server logs entry" logs_entry_complete
logs_not_flagged() {
  grep -Fq '<article class="legal__item" aria-labelledby="item-logs">' "$page" &&
    ! logs_entry | grep -Eq 'data-feature|data-brief-item|hidden|feature(-off|-all)?:'
}
assert "the server logs entry shows for every visitor (no flag)" logs_not_flagged
logs_in_production() {
  local out rc=0
  out=$(mktemp -d "${TMPDIR:-/tmp}/logs-entry.XXXXXX")
  "$root/.github/scripts/apply-features.sh" "$root" "$out/site" build >/dev/null || rc=1
  [ "$rc" -eq 0 ] && grep -Fq 'id="item-logs"' "$out/site/privacy.html" || rc=1
  rm -rf "$out"
  return "$rc"
}
assert "the production build keeps the server logs entry" logs_in_production

# --- #236 (C3): analytics retention and the Google Analytics cookies ---
analytics_entry() { awk '/id="item-analytics"/,/<\/article>/' "$page"; }
analytics_how_long() { analytics_entry | grep -Fq '<dt>How long</dt><dd>Google Analytics keeps the visit data for 14 months at most'; }
assert "the analytics entry states how long" analytics_how_long
cookies_part() { awk '/id="cookies"/,/id="recipients"/' "$page"; }
cookies_named() {
  local c
  c=$(cookies_part)
  [[ "$c" == *'<code>_ga</code>'*'2 years'* ]] && [[ "$c" == *'<code>_ga_G3EMR3CB02</code>'*'2 years'* ]]
}
assert "the Cookies part names _ga and _ga_G3EMR3CB02 and their duration" cookies_named
each_item_has_how_long() {
  python3 -I - "$page" <<'PY'
import re, sys
page = open(sys.argv[1], encoding='utf-8').read()
items = re.findall(r'<article class="legal__item".*?</article>', page, re.S)
bad = [re.search(r'id="([^"]+)"', a)[1] for a in items if '<dt>How long</dt>' not in a]
print('    no How long row: ' + ', '.join(bad)) if bad else None
sys.exit(1 if bad or not items else 0)
PY
}
assert "every entry has a How long row" each_item_has_how_long

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
