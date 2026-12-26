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

# The fake of the functions that send, for both checks.
fake_browser() {
  cat <<'JS'
// The browser functions that the tag sends with. Each records the URL.
function browser(window) {
  const out = [];
  window.fetch = (u) => { out.push(u); return Promise.resolve(); };
  window.navigator = { sendBeacon: (u) => { out.push(u); return true; } };
  window.XMLHttpRequest = class { open(m, u) { this.url = u; } send() { out.push(this.url); } };
  window.HTMLImageElement = class {};
  Object.defineProperty(window.HTMLImageElement.prototype, 'src', {
    configurable: true, get() { return ''; }, set(u) { out.push(u); },
  });
  return (url) => {
    out.length = 0;
    window.fetch(url);
    window.navigator.sendBeacon(url);
    const x = new window.XMLHttpRequest();
    x.open('POST', url);
    x.send();
    new window.HTMLImageElement().src = url;
    return out.length;
  };
}
const hit = 'https://region1.google-analytics.com/g/collect';
JS
}

behaviour() {
  { fake_browser; cat <<'JS'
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
  const send = browser(window);
  const timers = [];
  const left = { reloads: 0 };
  vm.runInNewContext(code, {
    window,
    setTimeout: (f) => timers.push(f),
    history: { state: null, replaceState() {} },
    location: { hostname: 'apexyard.ai', href: 'https://apexyard.ai/', reload: () => { left.reloads++; } },
    URL, Response,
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
  const run = () => timers.splice(0).forEach((f) => f());
  const blocked = () => head.children.filter((s) => s.content === "default-src 'none'").length;
  return { window, store, head, banner, reopen, win, press, run, blocked, left, send };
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

// Decline blocks the requests of the page, then reloads it, once.
for (const choice of ['granted', null]) {
  p = page(choice);
  if (choice) p.reopen.listeners.click(); else p.press('granted');
  assert.strictEqual(p.send(hit), 4, 'before Decline the requests pass');
  p.press('denied');
  assert.strictEqual(p.blocked(), 1, 'Decline blocks the requests before the reload');
  assert.strictEqual(p.send(hit), 0, 'no request to Google by any function');
  assert.strictEqual(p.send('/search.json'), 4, 'other requests pass');
  p.run();
  assert.strictEqual(p.left.reloads, 1, 'Decline reloads a page whose tag started');
}
p = page('granted');
p.store.set('ay-consent', 'denied');
p.win.storage({ key: 'ay-consent' });
p.win.pageshow({ persisted: true });
p.run();
assert.strictEqual(p.blocked(), 1, 'a Decline in another tab blocks the requests');
assert.strictEqual(p.left.reloads, 1);

for (const choice of ['denied', null]) {
  p = page(choice);
  if (!choice) p.press('denied');
  p.win.pageshow({ persisted: true });
  p.run();
  assert.strictEqual(p.blocked(), 0, 'no tag, no block');
  assert.strictEqual(p.left.reloads, 0, 'no tag, no reload');
}

p = page(null);
p.banner.listeners.keydown({ key: 'Escape' });
assert.strictEqual(p.store.get('ay-consent'), 'denied', 'Escape in the banner declines');
assert.strictEqual(google(p), 0);
JS
  } | node - "$root/docs-consent.js"
}
assert "the docs script keeps the consent contract" behaviour

# A product page that is open in a second tab, or that Back restores, must
# follow a choice made elsewhere. Runs the consent part of product.js.
product_follows() {
  { fake_browser; cat <<'JS'
const assert = require('node:assert');
const vm = require('node:vm');
const source = require('node:fs').readFileSync(process.argv[2], 'utf8');
const start = source.indexOf('// Cookie consent (same contract');
const end = source.indexOf('// Site flag and waitlist');
const part = source.slice(start, source.lastIndexOf('})();', end));
assert(start > 0 && end > start, 'the consent part is found');

function page(choice) {
  const store = new Map(choice ? [['ay-consent', choice]] : []);
  const win = {};
  const cookies = [];
  const banner = { hidden: true, offsetHeight: 0, addEventListener() {}, contains: () => true };
  const added = [];
  const timers = [];
  const left = { reloads: 0 };
  const window = {
    addEventListener(k, f) { win[k] = f; },
    loads: 0,
    calls: [],
    gtag(...a) { this.calls.push(a); },
  };
  window.ayLoadAnalytics = () => { window.loads++; window.ayAnalyticsLoaded = true; };
  if (choice === 'granted') window.ayLoadAnalytics();
  const send = browser(window);
  vm.runInNewContext(part, {
    window,
    analyticsOn: () => window.ayAnalyticsLoaded === true,
    setTimeout: (f) => timers.push(f),
    history: { state: null, replaceState() {} },
    location: { hostname: 'apexyard.ai', href: 'https://apexyard.ai/', reload: () => { left.reloads++; } },
    URL, Response,
    localStorage: { getItem: (k) => store.get(k) ?? null, removeItem: (k) => store.delete(k) },
    document: {
      getElementById: () => banner,
      querySelectorAll: () => [],
      addEventListener() {},
      documentElement: { style: {} },
      body: { style: {} },
      createElement: () => ({}),
      head: { appendChild: (n) => added.push(n) },
      set cookie(v) { cookies.push(v); },
    },
  });
  const elsewhere = (value) => {
    if (value) store.set('ay-consent', value); else store.delete('ay-consent');
  };
  return {
    window, banner, cookies, elsewhere, added, left, send,
    run: () => timers.splice(0).forEach((f) => f()),
    decline: () => win.click({ target: { closest: () => ({}) } }),
    escape: () => win.keydown({ key: 'Escape' }),
    tab: () => win.storage({ key: 'ay-consent' }),
    back: () => win.pageshow({ persisted: true }),
  };
}

for (const event of ['tab', 'back']) {
  let p = page('granted');
  p.elsewhere('denied');
  p[event]();
  assert.strictEqual(p.window['ga-disable-G-G3EMR3CB02'], true, event + ': a Decline stops the tag');
  assert.strictEqual(p.window.calls.at(-1)[2].analytics_storage, 'denied');
  assert(p.cookies.some((c) => c.startsWith('_ga=;') && c.includes('domain=.apexyard.ai')), event + ': cookies go');
  assert(p.cookies.some((c) => c.startsWith('_ga_G3EMR3CB02=;')));
  assert.strictEqual(p.banner.hidden, true);
  assert.strictEqual(p.added[0].content, "default-src 'none'", event + ': requests are blocked');
  p.run();
  assert.strictEqual(p.left.reloads, 1, event + ': the page reloads');

  p = page(null);
  assert.strictEqual(p.banner.hidden, false);
  p.elsewhere('denied');
  p[event]();
  assert.strictEqual(p.banner.hidden, true, event + ': no second question');
  assert.strictEqual(p.window.loads, 0);
  p.run();
  assert.strictEqual(p.left.reloads, 0, event + ': no tag, no reload');

  p = page(null);
  p.elsewhere('granted');
  p[event]();
  p[event]();
  assert.strictEqual(p.window.loads, 1, event + ': an Accept elsewhere loads the tag once');
  assert.strictEqual(p.banner.hidden, true);
}

// The Decline button and Escape, on a page whose tag started.
for (const gesture of ['decline', 'escape']) {
  let p = page('granted');
  p.banner.hidden = false;
  p[gesture]();
  assert.strictEqual(p.added[0].content, "default-src 'none'", gesture + ': requests are blocked first');
  assert.strictEqual(p.send(hit), 0, gesture + ': no request to Google by any function');
  assert.strictEqual(p.send('https://go.apexyard.ai/x'), 4, gesture + ': other requests pass');
  p.run();
  assert.strictEqual(p.left.reloads, 1, gesture + ': one reload');
  p = page('denied');
  p.banner.hidden = false;
  p[gesture]();
  p.run();
  assert.strictEqual(p.added.length + p.left.reloads, 0, gesture + ': no tag, no reload');
}
JS
  } | node - "$root/product.js"
}
assert "an open product page follows a choice made elsewhere" product_follows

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
