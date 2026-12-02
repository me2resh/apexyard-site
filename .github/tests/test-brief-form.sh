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
assert "product.js loads brief-form.js with the site files" \
  file_has "$root/product.js" "files.push('/brief-form.js')"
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
assert.strictEqual(api.helpLink({ topBarLink: '' }), '');
assert.strictEqual(api.helpLink({}), '');
assert.strictEqual(api.helpLink({ topBarLink: 'javascript:alert(1)' }), '');
assert.strictEqual(api.helpLink({ topBarLink: 'https://apexyard.ai/rollout' }), 'https://apexyard.ai/rollout');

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
  assert.strictEqual(r.els['#brief-status'].textContent, 'Check your inbox');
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
  then ok "brief-form.js behaves: hidden, 200, 429, 400, 503, network error, help link"
  else bad "brief-form.js behaviour check"
  fi
else
  bad "node is required for the behaviour check"
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
