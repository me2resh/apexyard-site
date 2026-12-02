#!/usr/bin/env bash
# #216: site fixes from the 2 Dec 2026 review.
# The hero story replays on return to view and on a tab click, and never plays with reduced motion.
# Star on GitHub shows a live count or no count. The top-bar switch and the creator video stay off.
# The blocked-merge story uses plain words. Text wrapping and the footer legal lines.
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
pass=0; fail=0
ok() { echo "  ok    $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; fail=$((fail + 1)); }
assert() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

home="$root/index.html"
css="$root/site.css"

# ---- Behaviour, run in node with a small fake DOM ----
js_tmp=$(mktemp -d)
trap 'rm -rf "$js_tmp"' EXIT
cat > "$js_tmp/behaviour.js" <<'JS'
const fs = require('fs');
const vm = require('vm');
const path = require('path');
const assert = require('assert');
const root = process.env.ROOT;
const read = name => fs.readFileSync(path.join(root, name), 'utf8');

// ---------- crew-hero.js ----------
function classList() {
  const set = new Set();
  return {
    add: c => set.add(c), remove: c => set.delete(c), contains: c => set.has(c),
    toggle: (c, on) => { if (on === undefined) on = !set.has(c); if (on) set.add(c); else set.delete(c); return on; },
    has: c => set.has(c)
  };
}
function el(attrs) {
  const a = Object.assign({}, attrs);
  const listeners = {};
  return {
    classList: classList(), offsetWidth: 1,
    getAttribute: k => (k in a ? a[k] : null), setAttribute: (k, v) => { a[k] = String(v); },
    addEventListener: (t, f) => { (listeners[t] = listeners[t] || []).push(f); },
    fire(t, e) { (listeners[t] || []).forEach(f => f(Object.assign({ currentTarget: this, target: this }, e))); },
    querySelector: () => null, querySelectorAll: () => []
  };
}
function heroWorld(reduce) {
  const hero = el({ 'data-run': 'clean' });
  hero.classList.add('is-playing');
  const card = el({});
  const runs = [el({ 'data-run': 'clean' }), el({ 'data-run': 'blocked' })];
  runs[0].classList.add('is-active');
  const tabs = [el({ 'data-run': 'clean', 'aria-pressed': 'true' }), el({ 'data-run': 'blocked', 'aria-pressed': 'false' })];
  card.querySelectorAll = s => (s === '.gc-run' ? runs : s === '.gc-tab' ? tabs : []);
  hero.querySelector = s => (s === '.gate-card' ? card : null);
  const observers = [];
  function IntersectionObserver(cb, opts) { this.cb = cb; this.opts = opts; this.targets = []; observers.push(this); }
  IntersectionObserver.prototype.observe = function (t) { this.targets.push(t); };
  IntersectionObserver.prototype.disconnect = function () { this.targets = []; };
  const plays = { n: 0 };
  const realAdd = hero.classList.add;
  hero.classList.add = c => { if (c === 'is-playing' && !hero.classList.has('gc-hold')) plays.n++; realAdd(c); };
  const window = { IntersectionObserver, matchMedia: q => ({ matches: reduce && q.indexOf('reduce') >= 0 }) };
  const document = { getElementById: id => (id === 'hero' ? hero : null) };
  vm.runInNewContext(read('crew-hero.js'), { window, document, IntersectionObserver });
  // start: the observer with a bottom margin; leave: the observer with no margin.
  const start = observers.find(o => o.opts.rootMargin);
  const leave = observers.find(o => !o.opts.rootMargin);
  const view = inView => {
    leave && leave.cb([{ isIntersecting: inView, intersectionRatio: inView ? 0.5 : 0 }]);
    start && start.cb([{ isIntersecting: inView, intersectionRatio: inView ? 0.5 : 0 }]);
  };
  return { hero, tabs, runs, plays, start, leave, view, observers };
}

{
  const w = heroWorld(false);
  assert(w.start && w.leave, 'two observers');
  assert(w.hero.classList.has('gc-hold'), 'holds before the card is in view');
  w.view(true);
  assert.strictEqual(w.plays.n, 1, 'plays once in view');
  assert(!w.hero.classList.has('gc-hold'), 'runs once in view');
  // A partial exit (ratio above 0) does not replay.
  w.leave.cb([{ isIntersecting: true, intersectionRatio: 0.1 }]);
  w.start.cb([{ isIntersecting: true, intersectionRatio: 0.1 }]);
  assert.strictEqual(w.plays.n, 1, 'no replay while part of the card is on screen');
  // Fully out, then back.
  w.view(false);
  assert(w.hero.classList.has('gc-hold'), 'rewinds and holds while out of view');
  assert.strictEqual(w.plays.n, 1, 'does not play out of view');
  w.view(true);
  assert.strictEqual(w.plays.n, 2, 'replays after the card left the viewport completely and came back');
  console.log('PASS  Replay on return to view');

  w.tabs[1].fire('click');
  assert.strictEqual(w.plays.n, 3, 'tab click plays');
  assert.strictEqual(w.hero.getAttribute('data-run'), 'blocked');
  assert(w.runs[1].classList.has('is-active') && !w.runs[0].classList.has('is-active'));
  assert.strictEqual(w.tabs[1].getAttribute('aria-pressed'), 'true');
  w.tabs[1].fire('click');
  assert.strictEqual(w.plays.n, 4, 'a click on the selected tab restarts it');
  console.log('PASS  Replay on tab click');
}
{
  const w = heroWorld(true);
  assert.strictEqual(w.observers.length, 0, 'no observer with reduced motion');
  assert(!w.hero.classList.has('gc-hold'), 'no hold with reduced motion');
  assert(!w.hero.classList.has('has-finale'), 'no finale with reduced motion');
  w.tabs[1].fire('click');
  assert.strictEqual(w.plays.n, 0, 'a tab click switches the example and plays nothing');
  assert.strictEqual(w.hero.getAttribute('data-run'), 'blocked');
  console.log('PASS  Reduced motion shows the finished state and plays nothing');
}

// ---------- gh-stars.js ----------
const stars = require(path.join(root, 'gh-stars.js'));
assert.strictEqual(stars.format(950), '950');
assert.strictEqual(stars.format(1234), '1.2k');
assert.strictEqual(stars.format(12345), '12k');
assert.strictEqual(stars.STAR_API, 'https://api.github.com/repos/me2resh/apexyard');

function storage(throwing) {
  const m = {};
  return {
    getItem: k => { if (throwing) throw new Error('blocked'); return k in m ? m[k] : null; },
    setItem: (k, v) => { if (throwing) throw new Error('blocked'); m[k] = String(v); }
  };
}
(async () => {
  global.window = { sessionStorage: storage(false) };
  let calls = 0;
  const okFetch = async (url, opts) => {
    calls++;
    assert.strictEqual(url, stars.STAR_API);
    assert(!opts.headers.Authorization, 'no token');
    assert.strictEqual(opts.credentials, 'omit');
    return { ok: true, json: async () => ({ stargazers_count: 1234 }) };
  };
  assert.strictEqual(await stars.load(okFetch, 1000), 1234, 'count loads');
  assert.strictEqual(await stars.load(okFetch, 2000), 1234, 'count from the cache');
  assert.strictEqual(calls, 1, 'one request in a session');
  console.log('PASS  Star count loads and is cached');

  global.window = { sessionStorage: storage(false) };
  assert.strictEqual(await stars.load(async () => ({ ok: false, status: 403, json: async () => ({}) }), 1), null, 'rate limit');
  assert.strictEqual(await stars.load(async () => { throw new Error('offline'); }, 1), null, 'network error');
  assert.strictEqual(await stars.load(async () => ({ ok: true, json: async () => ({ message: 'x' }) }), 1), null, 'no count in the body');
  assert.strictEqual(await stars.load(async () => ({ ok: true, json: async () => { throw new Error('bad json'); } }), 1), null, 'bad body');
  assert.strictEqual(await stars.load(null, 1), null, 'no fetch');
  global.window = { sessionStorage: storage(true) };
  assert.strictEqual(await stars.load(okFetch, 1), 1234, 'storage errors are ignored');
  console.log('PASS  Star count failures give no count');

  // ---------- site-switches.js ----------
  const sw = require(path.join(root, 'site-switches.js'));
  const cfgCtx = { window: {} };
  vm.runInNewContext(read('site-config.js'), cfgCtx);
  const cfg = cfgCtx.window.APEXYARD_SITE;
  assert.strictEqual(cfg.topBarLink, '', 'the top-bar switch is off');
  assert.strictEqual(cfg.creatorVideo.id, '', 'no video is configured');
  assert(/^  topBarLink: '[^']*',?$/m.test(read('site-config.js')), 'the switch is one line');

  function anchor() {
    const a = { 'class': 'mailto-cta', href: 'mailto:x', 'data-u': 'u', 'data-d': 'd', 'data-s': 's' };
    const cls = new Set(['key', 'mailto-cta']);
    return { a, cls, classList: { remove: c => cls.delete(c) }, setAttribute: (k, v) => { a[k] = v; }, removeAttribute: k => { delete a[k]; } };
  }
  let x = anchor();
  assert.strictEqual(sw.applyTopBar([x], cfg.topBarLink), false, 'off keeps the booking link');
  assert.strictEqual(x.a.href, 'mailto:x');
  assert(x.cls.has('mailto-cta'));
  for (const bad of ['javascript:alert(1)', 'http://example.org', '//example.org', ' ', 42, null]) {
    x = anchor();
    assert.strictEqual(sw.applyTopBar([x], bad), false, String(bad));
  }
  x = anchor();
  assert.strictEqual(sw.applyTopBar([x], 'https://example.org/rollout'), true, 'on points the button to the URL');
  assert.strictEqual(x.a.href, 'https://example.org/rollout');
  assert(!x.cls.has('mailto-cta') && !('data-u' in x.a));
  console.log('PASS  Top-bar switch: off by default, one line, safe targets only');

  assert.strictEqual(sw.applyVideo({}, cfg.creatorVideo, {}), false, 'no video while the id is empty');
  assert.strictEqual(sw.videoId({ id: 'abc"><x' }), '', 'a bad id is refused');
  assert.strictEqual(sw.playerSrc('abcdefABC12'), 'https://www.youtube-nocookie.com/embed/abcdefABC12?autoplay=1&rel=0');
  // A configured video: the facade shows, the player loads only on click.
  const made = [];
  const doc = {
    createElement: t => { const f = { tag: t, attrs: {}, setAttribute(k, v) { this.attrs[k] = v; }, focus() {} }; made.push(f); return f; },
    querySelectorAll: () => [empty]
  };
  const empty = { hidden: false };
  let click;
  const parent = { replaced: null, replaceChild(n) { this.replaced = n; } };
  const play = { attrs: {}, parentNode: parent, setAttribute(k, v) { this.attrs[k] = v; }, addEventListener: (t, f) => { click = f; } };
  const thumb = { attrs: {}, setAttribute(k, v) { this.attrs[k] = v; } };
  const label = { textContent: '' };
  const figure = { hidden: true, querySelector: s => ({ '[data-video-play]': play, '[data-video-thumb]': thumb, '[data-video-title]': label })[s] };
  assert.strictEqual(sw.applyVideo(figure, { id: 'abcdefABC12', title: 'A walkthrough' }, doc), true);
  assert.strictEqual(figure.hidden, false);
  assert.strictEqual(empty.hidden, true);
  assert.strictEqual(label.textContent, 'A walkthrough');
  assert.strictEqual(thumb.attrs.src, 'https://i.ytimg.com/vi/abcdefABC12/hqdefault.jpg');
  assert.strictEqual(made.length, 0, 'no player before the click');
  click();
  assert.strictEqual(made.length, 1);
  assert.strictEqual(made[0].tag, 'iframe');
  assert(made[0].attrs.src.startsWith('https://www.youtube-nocookie.com/embed/'));
  assert.strictEqual(parent.replaced, made[0]);
  console.log('PASS  Video: hidden while empty, facade then player on click');
})().catch(e => { console.error(e); process.exit(1); });
JS
if command -v node >/dev/null 2>&1; then
  if out=$(ROOT="$root" node "$js_tmp/behaviour.js" 2>&1); then
    printf '%s\n' "$out" | while IFS= read -r l; do echo "    $l"; done
    ok "behaviour: replay, reduced motion, star count, top-bar switch, video embed"
  else
    printf '%s\n' "$out" | while IFS= read -r l; do echo "    $l"; done
    bad "behaviour: replay, reduced motion, star count, top-bar switch, video embed"
  fi
else
  bad "node is needed for the behaviour checks"
fi

# ---- Hero markup ----
hero_html() { sed -n '/id="hero"/,/<\/section>/p' "$home"; }
star_button() {
  local line
  line=$(hero_html | grep -F 'data-gh-stars')
  [[ "$line" == *'href="https://github.com/me2resh/apexyard"'* ]] &&
    [[ "$line" == *'<span>Star on GitHub</span>'* ]] &&
    [[ "$line" == *'data-gh-stars-count hidden'* ]]
}
assert "the hero secondary button is Star on GitHub, links to the repository, count hidden until it loads" star_button
assert "Install ApexYard stays the primary button" bash -c "sed -n '/class=\"hero__actions\"/,/<\\/div>/p' '$home' | grep -Fq 'class=\"btn btn--primary\" href=\"#install\">Install ApexYard</a>'"
no_demo_in_hero_actions() { local t; t=$(sed -n '/class="hero__actions"/,/<\/div>/p' "$home"); [[ "$t" != *'Book a demo'* ]]; }
assert "Book a demo is gone from the hero buttons" no_demo_in_hero_actions
assert "the home page loads gh-stars.js" grep -Fq '<script src="/gh-stars.js" defer></script>' "$home"
topbar_unchanged() {
  local f
  for f in "$root"/*.html; do
    grep -q 'class="hdr__keys"' "$f" || continue
    grep -Fq '<a class="key key--primary key--sm mailto-cta" href="#" data-u="hello" data-d="apexyard.ai" data-s="Book a demo">' "$f" || { echo "    $f"; return 1; }
  done
}
assert "the top-bar booking link is unchanged on every page" topbar_unchanged
assert "product.js loads site-switches.js after the config" grep -Fq "['/site-config.js', '/waitlist.js', '/site-switches.js']" "$root/product.js"

# ---- Blocked-merge story ----
blocked_text() { sed -n '/class="gc-run gc-run--blocked"/,/<\/section>/p' "$home" | sed -e 's/<[^>]*>/ /g'; }
fixed_line() { sed -n '/class="gc-fix"/p' "$home" | sed -e 's/<a .*//' -e 's/<[^>]*>//g' | sed -e 's/^ *//'; }
assert "the Fixed line is the owner's text" test "$(fixed_line)" = 'Fixed. The agent can no longer see the key that unlocks your code. Hakim tested the fix three times before letting it through. '
assert "the Fixed line keeps the See the changes link" bash -c "grep -F 'class=\"gc-fix\"' '$home' | grep -Fq 'compare/c809c6e...22e1b67' && grep -F 'class=\"gc-fix\"' '$home' | grep -Fq 'See the changes'"
no_jargon() { local t; t=$(blocked_text); ! printf '%s\n' "$t" | grep -Eiq '(token|wrapper|(^|[^a-z])gh([^a-z]|$)|(^|[^a-z])cli([^a-z]|$)|--[a-z])'; }
assert "the blocked-merge story has no token, wrapper, CLI name or flag" no_jargon

# ---- Text ----
assert "the creator kit intro uses the owner's text" grep -Fq '<p class="section__lede">Facts, links and files for a video or post about ApexYard. Use any of it.</p>' "$root/creators.html"
assert "paragraphs use text-wrap: pretty" grep -Eq '^p, li, dd, figcaption, blockquote \{ text-wrap: pretty; \}' "$css"
assert "headings use text-wrap: balance" bash -c "grep -Fq 'h1, h2, h3 { font-family: var(--display); font-weight: 800; letter-spacing: -.02em; text-wrap: balance; }' '$css' && grep -Fq 'h4, h5, h6 { text-wrap: balance; }' '$css'"
assert "the step detail is set in the body font" bash -c "grep -E '^\\.gc-fact \\{' '$css' | grep -Fq 'var(--text)'"

# ---- Video ----
video_hidden() {
  grep -Fq '<figure class="video-embed" data-video-embed hidden>' "$root/creators.html" &&
    ! grep -Eq '<iframe' "$root/creators.html" && grep -Fq 'No examples yet.' "$root/creators.html"
}
assert "the creator video is hidden, no player in the page, the empty state stays" video_hidden

# ---- Footers ----
site_footers() {
  local f n=0
  for f in "$root"/*.html; do
    grep -q 'class="site-footer' "$f" || continue
    n=$((n + 1))
    sed -n '/<footer/,/<\/footer>/p' "$f" | grep -Fq '<div class="ftr__legal">' || { echo "    $f"; return 1; }
    [ "$(sed -n '/class="ftr__legal"/,/<\/div>/p' "$f" | grep -c '^      <p>')" -eq 2 ] || { echo "    lines $f"; return 1; }
  done
  [ "$n" -ge 13 ]
}
assert "every site footer has two legal lines" site_footers
assert "the docs footer has two legal lines with the dynamic version" bash -c "f='$root/docs-site/src/components/Footer.astro'; grep -Fq 'class=\"ay-footer__legal\"' \$f && grep -Fq '{source.repo} {source.tag}' \$f && grep -Fq '© 2026 ApexScript Ltd' \$f"
assert "footer link text never breaks across lines" bash -c "grep -Fq '.nw { white-space: nowrap; }' '$css' && grep -Fq '.ay-nw { white-space: nowrap; }' '$root/docs-site/src/styles/docs.css'"
assert "footer links keep one colour after a visit" bash -c "grep -Fq '.ftr__legal a:visited' '$css' && grep -Fq '.ay-footer__legal a:visited' '$root/docs-site/src/styles/docs.css'"

echo
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
