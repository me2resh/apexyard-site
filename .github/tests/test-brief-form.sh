#!/usr/bin/env bash
#
# #221. Brief request form guards: hidden by default, empty endpoint, the
# label, the honeypot, the live region, and the JSON body with three keys.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
page="$root/index.html"
js="$root/brief-form.js"
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }

file_has()   { grep -Fq -- "$2" "$1"; }
file_lacks() { ! grep -Fq -- "$2" "$1"; }
section() { awk '/data-brief hidden>/,/<\/section>/' "$page"; }
has() { [[ "$(section)" == *"$1"* ]]; }

assert "brief-form.js exists" test -f "$js"
assert "the section starts hidden in the HTML" \
  grep -Eq '<section[^>]*id="make-the-case"[^>]*data-brief hidden>' "$page"
assert "site-config.js has an empty briefEndpoint" \
  grep -Eq "^[[:space:]]+briefEndpoint: ''," "$root/site-config.js"
# #314: only staging.apexyard.ai gets the endpoint; every other host gets ''.
endpoint_for() {
  node -e '
    const vm = require("vm"), fs = require("fs");
    const ctx = { window: {} };
    if (process.argv[2] !== "none") ctx.location = { hostname: process.argv[2] };
    vm.runInNewContext(fs.readFileSync(process.argv[1], "utf8"), ctx);
    process.stdout.write(ctx.window.APEXYARD_SITE.briefEndpoint);
  ' "$root/site-config.js" "$1"
}
assert "staging.apexyard.ai gets the brief endpoint" \
  test "$(endpoint_for staging.apexyard.ai)" = "https://go.apexyard.ai/v1/signup"
for host in apexyard.ai www.apexyard.ai localhost staging.apexyard.ai.example.test none; do
  assert "$host gets an empty brief endpoint" test -z "$(endpoint_for "$host")"
done
assert "the email field has a visible label" has '<label for="brief-email">Email address</label>'
assert "the email field is type email, required, autocomplete email" \
  has 'type="email" id="brief-email" name="email" autocomplete="email" required'
assert "the honeypot is named website, out of the tab order, off, and hidden from readers" \
  has 'name="website" tabindex="-1" autocomplete="off"'
assert "the honeypot sits in an aria-hidden box" has 'class="brief__trap" aria-hidden="true"'
assert "the updates tick is hidden, disabled and has no name" \
  has '<div class="brief__updates" hidden>'
tick_has_no_name() { ! section | grep -E 'id="brief-updates"[^>]*name=|name="[^"]*"[^>]*id="brief-updates"' >/dev/null; }
assert "the updates tick has no name attribute" tick_has_no_name
assert "the updates tick is disabled" has 'id="brief-updates" disabled'
assert "the form has an aria-live polite region" has 'aria-live="polite"'
# The loader adds brief-form.js after site-config.js runs, and only when briefEndpoint is set.
loader_is_conditional() {
  local block
  block=$(awk '/var config = add\(files\[0\]\);/,/files.slice\(1\).forEach\(add\);/' "$root/product.js")
  [[ "$block" == *"config.addEventListener('load'"* ]] &&
    [[ "$block" == *"if (typeof c.briefEndpoint === 'string' && c.briefEndpoint.trim()) add('/brief-form.js');"* ]] &&
    [ "$(grep -c "brief-form.js'" "$root/product.js")" -eq 1 ]
}
assert "product.js loads brief-form.js only when briefEndpoint is set" loader_is_conditional

# --- The header key: "Get the brief" (owner approved 2 Dec 2026) ---
no_key_in_html() { ! git -C "$root" grep -q -E 'data-brief-key|Get the brief' -- '*.html'; }
assert "no shipped page has the Get the brief key in its HTML (briefEndpoint is empty)" no_key_in_html
assert "brief-form.js adds the key with the document icon, hidden from readers" \
  file_has "$js" '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true" focusable="false">'
assert "brief-form.js gives the key the text Get the brief" file_has "$js" "'<span>Get the brief</span>'"
assert "the key links to the section" file_has "$js" "a.setAttribute('href', '/#make-the-case');"
assert "the key uses the primary key style" file_has "$js" "a.className = 'key key--primary key--sm';"
assert "site.css styles the small key" file_has "$root/site.css" '.key--sm { min-height: 2.75rem;'

# --- The section: cover, list, promise ---
assert "the title is unchanged" has 'The ApexYard brief for your team</h2>'
assert "the lede is unchanged" has '<p class="section__lede">We email you the ApexYard brief to read and share.</p>'
assert "the cover has its alt text" \
  has 'alt="Page 1 of the ApexYard brief. The heading says that AI agents can write code quickly and that releasing it safely needs a defined process."'
assert "the cover has its caption" has '<figcaption>PDF &middot; 3 pages &middot; December 2026</figcaption>'
cover_files() {
  local w e
  for w in 236 472; do for e in avif webp png; do
    test -s "$root/img/brief/brief-cover-$w.$e" || { echo "    missing img/brief/brief-cover-$w.$e"; return 1; }
    [[ "$(section)" == *"/img/brief/brief-cover-$w.$e ${w}w"* ]] || { echo "    not in srcset: brief-cover-$w.$e"; return 1; }
  done; done
}
assert "the cover ships as avif, webp and png at 1x and 2x" cover_files
assert "the list is headed What is in it" has '<h3 class="brief__what-title" id="brief-what">What is in it</h3>'
list_items() {
  python3 -I - "$page" <<'PY'
import re, sys
page = open(sys.argv[1], encoding='utf-8').read()
sec = re.search(r'<section[^>]*id="make-the-case".*?</section>', page, re.S).group(0)
ul = re.search(r'<ul class="brief__list"[^>]*>(.*?)</ul>', sec, re.S).group(1)
items = re.findall(r'<li>(.*?)</li>', ul, re.S)
want = [
  ("How a change ships.", "Five steps, and the check that stops each one."),
  ("Questions leaders ask.", "Speed, rules an agent ignores, privacy, and how it fits the tools you have."),
  ("What your team gets.", "Diagrams, reports, decision records and plans, all files in Git."),
  ("What adoption takes.", "The install, /setup and /handover, the agents it works with, and what it costs."),
  ("Help rolling it out.", "What ApexScript offers teams that want a review or a guided rollout."),
]
assert len(items) == 5, len(items)
for li, (lead, rest) in zip(items, want):
    assert re.match(r'<svg class="brief__tick"[^>]*aria-hidden="true"', li), ('no hidden check icon', lead)
    assert ('<strong>' + lead + '</strong> ' + rest) in li, ('text', lead)
PY
}
assert "the list has the five items in order, each with a hidden check icon and bold lead words" list_items
promise_under_button() {
  local f
  f=$(awk '/<form class="brief__form"/,/<\/form>/' "$page")
  [[ "$f" == *'data-brief-submit>Email me the brief</button></p>'*'<p class="brief__promise">You get one email with the link. It works for 12 months. If you do not open it, we may send one reminder. Every email has an unsubscribe link. <a href="/privacy#item-brief">Privacy</a></p>'* ]] &&
    [[ "${f#*data-brief-submit>Email me the brief</button></p>}" == *'brief__promise'* ]]
}
assert "the promise line sits under the button and links to the privacy brief entry" promise_under_button
assert "privacy.html has the item-brief anchor" file_has "$root/privacy.html" '<h3 id="item-brief">'
# #236: the privacy entry hides with the form. Only brief-form.js shows it.
assert "the privacy brief entry is hidden in the HTML" \
  file_has "$root/privacy.html" '<article class="legal__item" aria-labelledby="item-brief" data-brief-item hidden>'
only_form_links_entry() {
  local hits
  hits=$(git -C "$root" grep -l -F 'item-brief' -- '*.html' '*.md.gen' '*.txt' '*.xml' 'docs-site/src/**' | grep -vx -e index.html -e privacy.html)
  [ -z "$hits" ] || { echo "    linked from: $hits"; return 1; }
}
assert "only the hidden form links the brief entry" only_form_links_entry

# --- The track (#221, review 6158008244): a hidden section stays off the rail ---
assert "site.js measures only sections that have a box" \
  file_has "$root/site.js" 'var shown = secs.filter(function (s) { return s.getClientRects().length > 0; });'
assert "site.js measures the track again on ay:sections" \
  file_has "$root/site.js" "document.addEventListener('ay:sections', layoutTrack);"
assert "brief-form.js sends ay:sections after it shows the section" \
  file_has "$js" "doc.dispatchEvent(new win.CustomEvent('ay:sections'));"
# #302: the home page has one straight rail (data-rail="straight"), so a hidden
# brief leaves the line whole. The brief sits between Install and the questions.
brief_between_install_and_questions() {
  python3 -I - "$page" <<'PY'
import re, sys
page = open(sys.argv[1], encoding='utf-8').read()
assert '<body data-home data-rail="straight">' in page, 'the home rail is not straight'
main = page[page.index('<main'):page.index('</main>')]
ids = re.findall(r'<section\b[^>]*\bclass="[^"]*\bsec\b[^"]*"[^>]*\bid="([^"]+)"', main)
k = ids.index('make-the-case')
assert ids[k - 1] == 'open-source' and ids[k + 1] == 'questions', ids
PY
}
assert "the brief sits between Install and the questions, on a straight rail" brief_between_install_and_questions
assert "brief-form.js sends JSON" file_has "$js" "'Content-Type': 'application/json'"
assert "brief-form.js body holds three keys only" \
  file_has "$js" 'JSON.stringify({ email: email, page: page, website: website })'
assert "brief-form.js sends the page path" file_has "$js" 'win.location.pathname'
assert "brief-form.js sends no cookie" file_has "$js" "credentials: 'omit'"
assert "brief-form.js sends an event name only" file_has "$js" "win.gtag('event', 'brief_request')"
no_email_to_analytics() { ! grep -E 'gtag\(.*(email|value)|dataLayer' "$js" >/dev/null; }
assert "brief-form.js gives no email to gtag or dataLayer" no_email_to_analytics

if command -v node >/dev/null 2>&1; then
  if node - "$root" <<'NODE'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const path = require('path');
const root = process.argv[2];
const src = fs.readFileSync(path.join(root, 'brief-form.js'), 'utf8');
const mod = { exports: {} };
vm.runInNewContext(src, { module: mod, setTimeout, clearTimeout });
const api = mod.exports;
assert.strictEqual(api.endpointOf({ briefEndpoint: '' }), '');
assert.strictEqual(api.endpointOf({ briefEndpoint: 'http://x.test/a' }), '');
assert.strictEqual(api.endpointOf({ briefEndpoint: 'https://go.apexyard.ai/brief' }), 'https://go.apexyard.ai/brief');
assert.deepStrictEqual(Object.keys(JSON.parse(api.buildBody('a@b.co', '/', ''))), ['email', 'page', 'website']);
// #236: the privacy entry shows only for a valid https endpoint.
for (const [cfg, want] of [[{ briefEndpoint: '' }, 0], [{ briefEndpoint: 'http://x.test/a' }, 0], [{}, 0], [{ briefEndpoint: 'https://go.apexyard.ai/brief' }, 1]]) {
  const item = { hidden: true };
  const d = { querySelectorAll: sel => (sel === '[data-brief-item]' ? [item] : []) };
  assert.strictEqual(api.showItems(d, cfg), want);
  assert.strictEqual(item.hidden, want === 0);
}
assert.strictEqual(api.helpLink({ topBarLink: '' }), '');
assert.strictEqual(api.helpLink({}), '');
assert.strictEqual(api.helpLink({ topBarLink: 'javascript:alert(1)' }), '');
assert.strictEqual(api.helpLink({ topBarLink: 'https://apexyard.ai/rollout' }), 'https://apexyard.ai/rollout');

// The header key: added to every header box, once, and only for a valid https endpoint.
function keyDoc(boxes) {
  const made = [];
  const list = Array.from({ length: boxes }, () => {
    const kids = [{ first: true }];
    return {
      kids,
      querySelector: sel => (sel === '[data-brief-key]' ? kids.find(k => k.attrs && 'data-brief-key' in k.attrs) || null : null),
      get firstChild() { return kids[0]; },
      insertBefore(n, ref) { kids.splice(kids.indexOf(ref), 0, n); }
    };
  });
  return {
    list, made,
    querySelectorAll: sel => (sel === '.hdr__keys' ? list : []),
    createElement: tag => { const n = { tag, attrs: {}, setAttribute(k, v) { this.attrs[k] = v; } }; made.push(n); return n; }
  };
}
for (const bad of ['', '   ', 'http://go.apexyard.ai/brief', 'javascript:alert(1)', '/brief']) {
  const d = keyDoc(2);
  assert.strictEqual(api.addHeaderKey(d, { briefEndpoint: bad }), 0, 'no key for ' + JSON.stringify(bad));
  assert.strictEqual(d.made.length, 0);
}
assert.strictEqual(api.addHeaderKey(keyDoc(1), {}), 0);
{
  const d = keyDoc(2);
  assert.strictEqual(api.addHeaderKey(d, { briefEndpoint: 'https://go.apexyard.ai/brief' }), 2);
  for (const box of d.list) {
    const k = box.kids[0];
    assert.strictEqual(k.tag, 'a');
    assert.strictEqual(k.className, 'key key--primary key--sm');
    assert.strictEqual(k.attrs.href, '/#make-the-case');
    assert.ok('data-brief-key' in k.attrs);
    assert.match(k.innerHTML, /^<svg class="ico"[^>]*aria-hidden="true"/);
    assert.match(k.innerHTML, /<span>Get the brief<\/span>$/);
    assert.ok(box.kids[1].first, 'the key comes first, left of the menu and theme buttons');
  }
  assert.strictEqual(api.addHeaderKey(d, { briefEndpoint: 'https://go.apexyard.ai/brief' }), 0, 'no second key');
}

// A small DOM stand-in to run the submit flow.
function el(extra) {
  const attrs = {}; const handlers = {};
  return Object.assign({
    hidden: false, disabled: false, value: '', textContent: '', classList: { add() {}, remove() {} },
    setAttribute(k, v) { attrs[k] = v; }, getAttribute: k => attrs[k], removeAttribute(k) { delete attrs[k]; },
    addEventListener(n, f) { handlers[n] = f; }, focus() { this.focused = true; }, attrs, handlers,
    checkValidity() { return /@/.test(this.value); }
  }, extra || {});
}
async function run(cfg, status, value, website, doFetch) {
  const els = {
    '[data-brief]': el(), '#brief-form': el(), '#brief-email': el({ value }), '#brief-website': el({ value: website }),
    '[data-brief-field]': el(), '#brief-error': el({ hidden: true }), '[data-brief-submit]': el(), '#brief-done': el({ hidden: true }),
    '#brief-status': el(), '[data-brief-help]': el({ hidden: true }), '[data-brief-help-link]': el()
  };
  els['[data-brief]'].querySelector = sel => els[sel] || null;
  const doc = { querySelector: sel => (sel === '[data-brief]' ? els['[data-brief]'] : null) };
  const win = { location: { pathname: '/' }, setTimeout, clearTimeout, AbortController };
  const shown = api.init(doc, win, cfg, doFetch);
  if (shown) { els['#brief-form'].handlers.submit({ preventDefault() {} }); await new Promise(r => setTimeout(r, 20)); }
  return { els, shown };
}
(async () => {
  let called = 0;
  let r = await run({ briefEndpoint: '' }, 200, 'a@b.co', '', () => { called++; });
  assert.strictEqual(r.shown, false); assert.strictEqual(r.els['[data-brief]'].hidden, true); assert.strictEqual(called, 0);
  let seen;
  const ok = status => (u, o) => { seen = { u, o }; return Promise.resolve({ status }); };
  r = await run({ briefEndpoint: 'https://go.apexyard.ai/brief', topBarLink: '' }, 200, 'a@b.co', '', ok(200));
  assert.strictEqual(r.els['[data-brief]'].hidden, false);
  assert.deepStrictEqual(JSON.parse(seen.o.body), { email: 'a@b.co', page: '/', website: '' });
  assert.strictEqual(seen.o.headers['Content-Type'], 'application/json');
  assert.strictEqual(r.els['#brief-done'].hidden, false); assert.strictEqual(r.els['[data-brief-help]'].hidden, true);
  assert.strictEqual(r.els['#brief-status'].textContent, 'Thank you. We will email you the brief.');
  r = await run({ briefEndpoint: 'https://go.apexyard.ai/brief', topBarLink: 'https://apexyard.ai/rollout' }, 429, 'a@b.co', '', ok(429));
  assert.strictEqual(r.els['#brief-done'].hidden, false); assert.strictEqual(r.els['[data-brief-help]'].hidden, false);
  assert.strictEqual(r.els['[data-brief-help-link]'].attrs.href, 'https://apexyard.ai/rollout');
  r = await run({ briefEndpoint: 'https://go.apexyard.ai/brief' }, 400, 'a@b.co', '', ok(400));
  assert.strictEqual(r.els['#brief-done'].hidden, true); assert.strictEqual(r.els['#brief-email'].value, 'a@b.co');
  assert.strictEqual(r.els['#brief-email'].attrs['aria-invalid'], 'true'); assert.strictEqual(r.els['#brief-email'].focused, true);
  assert.strictEqual(r.els['#brief-error'].hidden, false); assert.strictEqual(r.els['[data-brief-submit]'].disabled, false);
  r = await run({ briefEndpoint: 'https://go.apexyard.ai/brief' }, 503, 'a@b.co', '', ok(503));
  assert.strictEqual(r.els['#brief-done'].hidden, true); assert.match(r.els['#brief-status'].textContent, /Try again/);
  assert.strictEqual(r.els['[data-brief-submit]'].disabled, false);
  r = await run({ briefEndpoint: 'https://go.apexyard.ai/brief' }, 0, 'a@b.co', '', () => Promise.reject(new Error('net')));
  assert.match(r.els['#brief-status'].textContent, /Try again/);
  called = 0;
  r = await run({ briefEndpoint: 'https://go.apexyard.ai/brief' }, 0, 'nope', '', () => { called++; return Promise.resolve({ status: 200 }); });
  assert.strictEqual(called, 0); assert.strictEqual(r.els['#brief-email'].attrs['aria-invalid'], 'true');
})().catch(e => { console.error(e); process.exit(1); });
NODE
  then ok "brief-form.js behaves: header key, hidden, 200, 429, 400, 503, network error, help link"
  else bad "brief-form.js behaviour check"
  fi
else
  bad "node is required for the behaviour check"
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
