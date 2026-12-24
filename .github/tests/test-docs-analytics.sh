#!/usr/bin/env bash
#
# #341. Google Analytics on the /docs pages, and separate events for the two
# install copy buttons.
#
# Checks:
#   - docs-consent.js sends nothing to Google before Accept and after
#     Decline, and shares the stored choice with the site (run in node with a
#     small fake page);
#   - it uses the same property and consent defaults as the site gtag block;
#   - the docs load it as an external file, and the docs footer can reopen
#     the choice;
#   - the brew and npx buttons send their own events, and no file sends
#     quickstart_copy;
#   - privacy.html names the docs under analytics.
# Needs node. No network, no npm install.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
assert() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n"; fi; }
has() { grep -qF -- "$2" "$root/$1"; }

behaviour() {
  node - "$root/docs-consent.js" <<'JS'
const assert = require('node:assert');
const vm = require('node:vm');
const code = require('node:fs').readFileSync(process.argv[2], 'utf8');

function page(choice) {
  const store = new Map(choice ? [['ay-consent', choice]] : []);
  const make = () => ({
    attrs: {}, children: [], listeners: {}, hidden: false, offsetHeight: 100,
    setAttribute(k, v) { this.attrs[k] = v; },
    getAttribute(k) { return this.attrs[k]; },
    appendChild(c) { this.children.push(c); return c; },
    insertBefore(c) { this.children.unshift(c); return c; },
    addEventListener(k, f) { this.listeners[k] = f; },
    querySelector() { return { focus() {} }; },
    focus() {},
  });
  const head = make();
  const body = make();
  const reopen = make();
  const win = {};
  const window = { addEventListener(k, f) { win[k] = f; } };
  vm.runInNewContext(code, {
    window,
    localStorage: {
      getItem: (k) => store.get(k) ?? null,
      setItem: (k, v) => store.set(k, v),
      removeItem: (k) => store.delete(k),
    },
    document: {
      head, body,
      documentElement: { style: { setProperty() {} } },
      createElement: make,
      createTextNode: make,
      querySelector: () => null,
      querySelectorAll: () => [reopen],
    },
  });
  const banner = body.children[0];
  const press = (value) => banner.listeners.click({ target: { closest: () => ({ getAttribute: () => value }) } });
  return { window, store, head, banner, reopen, win, press };
}
const google = (p) => p.head.children.filter((s) => /google/.test(s.src)).length;

let p = page(null);
assert.strictEqual(google(p), 0, 'no Google request before a choice');
assert.strictEqual(p.banner.hidden, false, 'a new visitor gets the question');
assert.strictEqual(p.window.dataLayer.length, 0, 'nothing is queued before Accept');
p.press('granted');
assert.strictEqual(google(p), 1, 'Accept loads the tag once');
assert.strictEqual(p.store.get('ay-consent'), 'granted');
assert.strictEqual(p.banner.hidden, true);

p.reopen.listeners.click();
assert.strictEqual(p.banner.hidden, false, 'the footer button asks again');
assert.strictEqual(p.window['ga-disable-G-G3EMR3CB02'], true, 'reopen stops the tag');
p.press('denied');
assert.strictEqual(p.store.get('ay-consent'), 'denied');
assert.strictEqual(p.window['ga-disable-G-G3EMR3CB02'], true, 'Decline stops the tag');

p = page('granted');
assert.strictEqual(google(p), 1, 'a stored Accept loads the tag');
assert.strictEqual(p.banner.hidden, true, 'and asks no second question');
p.store.set('ay-consent', 'denied');
p.win.pageshow({ persisted: true });
assert.strictEqual(p.window['ga-disable-G-G3EMR3CB02'], true, 'a Decline elsewhere stops the tag after Back');

p = page('denied');
assert.strictEqual(google(p), 0, 'a stored Decline sends nothing');
assert.strictEqual(p.banner.hidden, true);
assert.strictEqual(p.window.dataLayer.length, 0);

p = page(null);
p.banner.listeners.keydown({ key: 'Escape' });
assert.strictEqual(p.store.get('ay-consent'), 'denied', 'Escape in the banner declines');
assert.strictEqual(google(p), 0);
JS
}
assert "the docs script keeps the consent contract" behaviour

assert "same property as the site" has docs-consent.js "var ID = 'G-G3EMR3CB02';"
defaults() { # <file>
  grep -E "^[[:space:]]*'(ad_storage|ad_user_data|ad_personalization|analytics_storage)': " "$root/$1" | tr -d ' '
}
assert "same consent defaults as the site gtag block" test "$(defaults docs-consent.js)" = "$(defaults privacy.html)"
assert "the docs load the external script" \
  has docs-site/astro.config.mjs "{ tag: 'script', attrs: { src: '/docs-consent.js', defer: true } },"
assert "the docs footer can reopen the choice" has docs-site/src/components/Footer.astro 'data-consent-reopen'

assert "the brew button sends install_copy_brew" \
  has index.html 'data-copy-target="cmd-brew" data-copy-event="install_copy_brew"'
assert "the npx button sends install_copy_npx" \
  has index.html 'data-copy-target="cmd-npx" data-copy-event="install_copy_npx"'
no_quickstart_copy() { ! grep -qF 'quickstart_copy' "$root"/*.html "$root"/*.js; }
assert "no page or script sends quickstart_copy" no_quickstart_copy

assert "privacy.html names the docs under analytics" \
  has privacy.html 'on the product pages and on the docs pages under <code>/docs</code>.'

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
