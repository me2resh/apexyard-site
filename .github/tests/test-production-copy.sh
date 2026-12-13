#!/usr/bin/env bash
#
# #268. The production build of apexyard.ai describes only the free MIT
# framework. Owner copy decisions of 8 Dec 2026.
#
# The test builds the production tree in the same way as deploy-aws.yml:
#   apply-features.sh with SITE_FEATURES_PRODUCTION (the value is "build"),
#   then public-tree.sh with the files that production drops.
# Then it scans every published text file (*.html, *.md, *.txt, *.xml,
# *.json) and every published file name.
#
# Checks:
#   - no price (an amount in pounds, euros or dollars, or a per-month or
#     per-seat rate);
#   - no paid-plan wording (pricing, paid, subscription, plan names,
#     assessment bookings, readiness calls);
#   - none of the three internal service names;
#   - the paid pages and the waitlist page are not published;
#   - the privacy notice has no Waitlist part and no Call bookings part, and
#     the Brief request part stays hidden while briefEndpoint is empty;
#   - every page with the shared footer links "What ApexScript offers" to
#     https://apexscript.com.
# A control run scans the tree with every feature on. The scan must find the
# paid wording there, so the scan cannot pass because it reads nothing.
#
# If SITE_FEATURES_PRODUCTION changes in the repository settings, change
# PROD_FEATURES below too.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
PROD_FEATURES=build
ALL_FEATURES=build,buildpage,gate,readiness,pricing,cockpit,upcoming
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

build_tree() { # <out> <features>
  bash "$root/.github/scripts/apply-features.sh" "$root" "$1.featured" "$2" >/dev/null &&
    bash "$root/.github/scripts/public-tree.sh" "$1.featured" "$1" previews.html staging-only.js install >/dev/null
}
build_tree "$tmp/prod" "$PROD_FEATURES" || { echo "  FAIL  the production tree builds"; exit 1; }
build_tree "$tmp/all" "$ALL_FEATURES" || { echo "  FAIL  the all-features tree builds"; exit 1; }

python3 -I - "$tmp/prod" "$tmp/all" "$root" <<'PY'
import re
import sys
from pathlib import Path

prod, full, src = (Path(a) for a in sys.argv[1:4])
bad = 0
passed = 0

def check(name, ok, detail=''):
    global bad, passed
    if ok:
        passed += 1
        print('  ok    ' + name)
    else:
        bad += 1
        print('  FAIL  ' + name + (': ' + detail if detail else ''))

# Internal service names. They must not appear on any public page.
INTERNAL = re.compile(r'readiness[ _-]report|short[ _-]review|full[ _-]assessment', re.I)
# Prices: an amount in a currency, or a rate.
PRICE = re.compile(r'[£€]\s?\d|&pound;\s?\d|&euro;\s?\d|\$\s?\d|\bper (?:month|seat|user|year)\b|/(?:month|mo|seat)\b', re.I)
# Paid-plan wording.
PAID = re.compile(
    r'\bpricing\b|\bpaid\b|\bsubscriptions?\b|\bFounding Access\b|'
    r'\b(?:Startup|Team|Enterprise|Pro) plan\b|\bBook an assessment\b|'
    r'\breadiness call\b|(?<!handover )(?<!handover-)\bassessments?\b',
    re.I)
PRICE_EXEMPT = set()

def text_files(tree):
    for p in sorted(tree.rglob('*')):
        if p.is_file() and p.suffix in {'.html', '.md', '.txt', '.xml', '.json'}:
            yield p

def scan(tree):
    hits = []
    for p in text_files(tree):
        rel = p.relative_to(tree).as_posix()
        text = p.read_text(errors='replace')
        rules = [('internal name', INTERNAL), ('paid wording', PAID)]
        if rel not in PRICE_EXEMPT:
            rules.append(('price', PRICE))
        for label, rule in rules:
            for m in rule.finditer(text):
                hits.append('%s: %s "%s"' % (rel, label, m.group(0)))
    for p in sorted(tree.rglob('*')):
        rel = p.relative_to(tree).as_posix()
        if INTERNAL.search(rel) or re.search(r'pricing|readiness', rel, re.I):
            hits.append('%s: file name' % rel)
    return hits

pages = list(text_files(prod))
check('the scan reads the production pages (%d files)' % len(pages), len(pages) > 20)
hits = scan(prod)
check('production build: no price, no paid wording, no internal name', not hits, '; '.join(hits[:12]))

control = scan(full)
check('control: the all-features tree has paid wording, so the scan works', len(control) > 5)

for page in ('pricing.html', 'readiness.html', 'cockpit.html', 'gate.html', 'waitlist.html',
             'build.html', 'previews.html', 'apexdock/index.html', 'staging-only.js'):
    check('production does not publish ' + page, not (prod / page).exists())

sitemap = (prod / 'sitemap.xml').read_text()
for path in ('/pricing', '/readiness', '/cockpit', '/gate', '/waitlist', '/apexdock'):
    check('sitemap.xml has no ' + path, 'https://apexyard.ai' + path + '<' not in sitemap and 'https://apexyard.ai' + path + '/' not in sitemap)

privacy = (prod / 'privacy.html').read_text()
check('privacy.html: no Waitlist part', 'item-waitlist' not in privacy)
check('privacy.html: no Call bookings part', 'item-calls' not in privacy)
emails = re.search(r'<article class="legal__item" aria-labelledby="item-emails">(.*?)</article>', privacy, re.S)
emails_text = emails.group(1) if emails else ''
check('privacy.html: the Emails to us part is in production, with no flag', emails is not None)
check('privacy.html: Emails to us states what, why, basis, period and rights',
      all(s in emails_text for s in ('<dt>What</dt>', 'your email address, your name if you give it, and your message',
                                     '<dt>Why</dt><dd>To reply to you.', 'legitimate interests',
                                     '<dt>How long</dt><dd>12 months after our last contact with you.',
                                     'access, correction or erasure', 'Information Commissioner')))
check('privacy.html: Emails to us names no link that production lacks', 'Book a call' not in emails_text)
check('privacy.html: Last updated is 13 December 2026', 'Last updated: 13 December 2026.' in privacy)
check('privacy.html: meta description names no waitlist or brief',
      not re.search(r'<meta[^>]*description[^>]*(?:waitlist|brief)', privacy, re.I))
check('privacy.html: the Brief request part stays hidden',
      re.search(r'<article\b[^>]*aria-labelledby="item-brief"[^>]*\bdata-brief-item hidden\b', privacy) is not None)
config = (src / 'site-config.js').read_text()
check('site-config.js: briefEndpoint is the brief API (#316)', "briefEndpoint: 'https://go.apexyard.ai/v1/signup'," in config)
check('privacy.html: the Brief request part names the owner alert email (#316)',
      'ApexScript Ltd gets an email in the company mailbox with your address and the time.' in privacy)
check('site-config.js: waitlistEndpoint is empty', "waitlistEndpoint: ''" in config)

offer = '<a href="https://apexscript.com" target="_blank" rel="noopener">What ApexScript offers ↗</a>'
footed = [p for p in prod.glob('*.html') if '<!-- BEGIN shared:footer -->' in p.read_text()]
missing = [p.name for p in footed if offer not in p.read_text()]
check('the shared footer is on the production pages (%d)' % len(footed), len(footed) > 7)
check('every shared footer links What ApexScript offers', not missing, ','.join(missing))
llms = (prod / 'llms.txt').read_text()
check('llms.txt lists What ApexScript offers', '[What ApexScript offers ↗](https://apexscript.com)' in llms)

print('\n%d passed, %d failed' % (passed, bad))
sys.exit(1 if bad else 0)
PY
