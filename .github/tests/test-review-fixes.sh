#!/usr/bin/env bash
# #216: site fixes from the 2 Dec 2026 review.
# The hero picture and the card each replay on return to view (#305), the card replays on a tab click, and nothing plays with reduced motion.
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
  // Since #302 the card wrapper has display: contents. It has no box, so it never intersects.
  // Only its example panels (.gc-run) have a box on screen (#305).
  const card = el({});
  const runs = [el({ 'data-run': 'clean' }), el({ 'data-run': 'blocked' })];
  runs[0].classList.add('is-active');
  const tabs = [el({ 'data-run': 'clean', 'aria-pressed': 'true' }), el({ 'data-run': 'blocked', 'aria-pressed': 'false' })];
  card.querySelectorAll = s => (s === '.gc-run' ? runs : s === '.gc-tab' ? tabs : []);
  const art = el({});
  const lastLight = el({});
  const otherLight = el({});
  art.querySelector = s => (s === '.hero-crew__floor i:nth-child(5)' ? lastLight : null);
  hero.querySelector = s => (s === '.gate-card' ? card : s === '.hero-crew__art' ? art : null);
  const observers = [];
  function IntersectionObserver(cb, opts) { this.cb = cb; this.opts = opts; this.targets = []; observers.push(this); }
  IntersectionObserver.prototype.observe = function (t) { this.targets.push(t); };
  IntersectionObserver.prototype.disconnect = function () { this.targets = []; };
  // Count the plays of each scene: an is-playing add while the scene is not held.
  const plays = { card: 0, art: 0, hero: 0 };
  [['card', card], ['art', art], ['hero', hero]].forEach(([k, node]) => {
    const realAdd = node.classList.add;
    node.classList.add = c => { if (c === 'is-playing' && !node.classList.has('gc-hold')) plays[k]++; realAdd(c); };
  });
  const window = { IntersectionObserver, matchMedia: q => ({ matches: reduce && q.indexOf('reduce') >= 0 }) };
  const document = { getElementById: id => (id === 'hero' ? hero : null) };
  vm.runInNewContext(read('crew-hero.js'), { window, document, IntersectionObserver });
  // start: the observer with a bottom margin; leave: the observer with no margin.
  const start = observers.find(o => o.opts.rootMargin);
  const leave = observers.find(o => !o.opts.rootMargin);
  const e = (target, on) => ({ target, isIntersecting: on, intersectionRatio: on ? 0.5 : 0 });
  // The card wrapper never intersects. The active panel intersects when the card is on screen.
  const cardView = on => {
    leave && leave.cb([e(card, false), e(runs[0], on), e(runs[1], false)]);
    start && start.cb([e(card, false), e(runs[0], on), e(runs[1], false)]);
  };
  const artView = on => {
    leave && leave.cb([e(art, on)]);
    start && start.cb([e(art, on)]);
  };
  return { hero, tabs, runs, plays, start, leave, cardView, artView, observers, card, art, lastLight, otherLight };
}

{
  const w = heroWorld(false);
  assert(w.start && w.leave, 'two observers');
  assert(!w.hero.classList.has('is-playing'), 'the scenes carry the play class, not the whole hero');
  assert(w.card.classList.has('gc-hold') && w.art.classList.has('gc-hold'), 'both scenes hold before they are in view');
  assert(w.art.classList.has('has-finale'), 'the picture has the finale');
  assert(w.start.targets.includes(w.runs[0]), 'the script watches the card panels, which have a box');

  // The picture is on screen at the top of the page: it plays on its own. The card waits.
  w.artView(true);
  assert.strictEqual(w.plays.art, 1, 'the picture plays when it is in view');
  assert(!w.art.classList.has('gc-hold'), 'the picture runs');
  assert(w.card.classList.has('gc-hold'), 'the card still waits below the fold');

  // The finale starts when the last floor light ends, and not on another animation.
  w.art.fire('animationend', { target: w.otherLight });
  assert(!w.art.classList.has('is-finale'), 'no finale on another light');
  w.art.fire('animationend', { target: w.lastLight });
  assert(w.art.classList.has('is-finale'), 'Hadi joins when the last floor light ends');
  console.log('PASS  The picture plays on its own and Hadi joins late');

  // The card wrapper never intersects (display: contents). Its panel does, so the card plays.
  w.cardView(true);
  assert.strictEqual(w.plays.card, 1, 'the card plays once its panel is in view');
  assert(!w.card.classList.has('gc-hold'), 'the card runs once in view');
  // A partial exit (ratio above 0) does not replay.
  w.leave.cb([{ target: w.runs[0], isIntersecting: true, intersectionRatio: 0.1 }]);
  w.start.cb([{ target: w.runs[0], isIntersecting: true, intersectionRatio: 0.1 }]);
  assert.strictEqual(w.plays.card, 1, 'no replay while part of the card is on screen');
  // The picture leaves the viewport completely: only the picture rewinds.
  w.artView(false);
  assert(w.art.classList.has('gc-hold') && !w.art.classList.has('is-finale'), 'the picture rewinds and holds while out of view');
  assert(!w.card.classList.has('gc-hold'), 'the card does not rewind while it is on screen');
  // The card leaves completely, then comes back.
  w.cardView(false);
  assert(w.card.classList.has('gc-hold'), 'the card rewinds and holds while out of view');
  assert.strictEqual(w.plays.card, 1, 'the card does not play out of view');
  w.cardView(true);
  assert.strictEqual(w.plays.card, 2, 'the card replays after it left the viewport completely and came back');
  w.artView(true);
  assert.strictEqual(w.plays.art, 2, 'the picture replays when it comes back');
  console.log('PASS  Each scene replays on return to view');

  // A tab click plays the card, and the picture too while it is on screen.
  w.tabs[1].fire('click');
  assert.strictEqual(w.plays.card, 3, 'tab click plays the card');
  assert.strictEqual(w.plays.art, 3, 'tab click plays the picture while it is on screen');
  assert.strictEqual(w.hero.getAttribute('data-run'), 'blocked');
  assert.strictEqual(w.card.getAttribute('data-run'), 'blocked');
  assert.strictEqual(w.art.getAttribute('data-run'), 'blocked');
  assert(w.runs[1].classList.has('is-active') && !w.runs[0].classList.has('is-active'));
  assert.strictEqual(w.tabs[1].getAttribute('aria-pressed'), 'true');
  w.tabs[1].fire('click');
  assert.strictEqual(w.plays.card, 4, 'a click on the selected tab restarts the card');
  // With the picture off screen, a new example rewinds it, so it plays the new example on return.
  w.artView(false);
  w.tabs[0].fire('click');
  assert.strictEqual(w.plays.card, 5, 'the other tab plays the card');
  assert(w.art.classList.has('gc-hold'), 'the picture waits off screen with the new example');
  w.artView(true);
  assert.strictEqual(w.plays.art, 4, 'the picture plays the new example when it comes back');
  assert.strictEqual(w.plays.hero, 0, 'the whole hero never plays as one story');
  console.log('PASS  Replay on tab click');
}
{
  const w = heroWorld(true);
  assert.strictEqual(w.observers.length, 0, 'no observer with reduced motion');
  assert(w.hero.classList.has('is-playing'), 'the hero keeps its finished state');
  assert(!w.card.classList.has('gc-hold') && !w.art.classList.has('gc-hold'), 'no hold with reduced motion');
  assert(!w.art.classList.has('has-finale') && !w.hero.classList.has('has-finale'), 'no finale with reduced motion');
  w.tabs[1].fire('click');
  assert.strictEqual(w.plays.card + w.plays.art, 0, 'a tab click switches the example and plays nothing');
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
    const clicks = [];
    return { a, cls, clicks, classList: { remove: c => cls.delete(c) }, setAttribute: (k, v) => { a[k] = v; }, removeAttribute: k => { delete a[k]; }, addEventListener: (t, f) => { if (t === 'click') clicks.push(f); } };
  }
  let x = anchor();
  assert.strictEqual(sw.applyTopBar([x], cfg.topBarLink), false, 'off keeps the booking link');
  assert.strictEqual(x.a.href, 'mailto:x');
  assert(x.cls.has('mailto-cta'));
  for (const bad of ['javascript:alert(1)', 'http://example.org', '//example.org', '/\\example.org', '/\\\\example.org', '/a\\b', ' ', 42, null]) {
    x = anchor();
    assert.strictEqual(sw.applyTopBar([x], bad), false, String(bad));
  }
  x = anchor();
  assert.strictEqual(sw.applyTopBar([x], 'https://example.org/rollout'), true, 'on points the button to the URL');
  assert.strictEqual(x.a.href, 'https://example.org/rollout');
  assert(!x.cls.has('mailto-cta') && !('data-u' in x.a));
  const events = [];
  global.window = { ayAnalyticsLoaded: true, gtag: (kind, name) => events.push(name) };
  x.clicks.forEach(f => f());
  assert.deepStrictEqual(events, ['topbar_link_click'], 'the switched link has its own analytics event');
  assert(/if \(a\.classList\.contains\('mailto-cta'\)\) track\('mailto_click'\)/.test(read('product.js')), 'product.js counts mail clicks only on mail links');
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
  assert.strictEqual(made[0].attrs.sandbox, 'allow-scripts allow-same-origin allow-presentation', 'the player is sandboxed');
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
    [[ "$line" == *'<span class="gh-star__count is-loading" data-gh-stars-count aria-hidden="true"></span>'* ]]
}
assert "the hero secondary button is Star on GitHub, links to the repository, count place kept while it loads" star_button
assert "Install ApexYard stays the primary button" bash -c "sed -n '/class=\"hero__actions\"/,/<\\/div>/p' '$home' | grep -Fq 'class=\"btn btn--primary\" href=\"#install\">Install ApexYard</a>'"
no_demo_in_hero_actions() { local t; t=$(sed -n '/class="hero__actions"/,/<\/div>/p' "$home"); [[ "$t" != *'Book a demo'* ]]; }
assert "Book a demo is gone from the hero buttons" no_demo_in_hero_actions
no_demo_anywhere() { ! git -C "$root" grep -q -i -E 'book a demo|book-a-demo' -- '*.html' '*.md.gen' '*.txt' '*.xml'; }
assert "no page, markdown alternate, llms file or privacy entry offers Book a demo" no_demo_anywhere
assert "the home page loads gh-stars.js" grep -Fq '<script src="/gh-stars.js" defer></script>' "$home"
topbar_keeps_toggles_without_demo() {
  local f
  for f in "$root"/*.html; do
    grep -q 'class="hdr__keys"' "$f" || continue
    local keys; keys=$(sed -n '/class="hdr__keys"/,/<\/header>/p' "$f")
    [[ "$keys" != *'Book a demo'* && "$keys" != *'mailto-cta'* ]] || { echo "    demo link in $f"; return 1; }
    [[ "$keys" == *'class="nav-toggle"'* && "$keys" == *'data-theme-toggle'* ]] || { echo "    toggle missing in $f"; return 1; }
  done
}
assert "no page header has a demo link, and each keeps the menu and theme toggles" topbar_keeps_toggles_without_demo
assert "product.js loads site-switches.js after the config" grep -Fq "['/site-config.js', '/waitlist.js', '/site-switches.js']" "$root/product.js"

# ---- Blocked-merge story ----
blocked_text() { sed -n '/class="gc-run gc-run--blocked"/,/<\/section>/p' "$home" | sed -e 's/<[^>]*>/ /g'; }
fixed_line() { sed -n '/class="gc-fix"/p' "$home" | sed -e 's/<a .*//' -e 's/<[^>]*>//g' | sed -e 's/^ *//'; }
assert "the Fixed line is the owner's text" test "$(fixed_line)" = 'Fixed. The agent can no longer see the key that gives access to your code. Hakim tests the fix three times before approving it. '
assert "the Fixed line keeps the See the changes link" bash -c "grep -F 'class=\"gc-fix\"' '$home' | grep -Fq 'compare/c809c6e...22e1b67' && grep -F 'class=\"gc-fix\"' '$home' | grep -Fq 'See the changes'"
no_jargon() { local t; t=$(blocked_text); ! printf '%s\n' "$t" | grep -Eiq '(token|wrapper|(^|[^a-z])gh([^a-z]|$)|(^|[^a-z])cli([^a-z]|$)|--[a-z])'; }
assert "the blocked-merge story has no token, wrapper, CLI name or flag" no_jargon

# ---- Text ----
assert "the creator kit intro uses the owner's text" grep -Fq '<p class="section__lede">Facts, links and files for a video or post about ApexYard. Use any of it.</p>' "$root/creators.html"
assert "paragraphs use text-wrap: pretty" grep -Eq '^p, li, dd, figcaption, blockquote \{ text-wrap: pretty; \}' "$css"
assert "headings use text-wrap: balance" bash -c "grep -Fq 'h1, h2, h3 { font-family: var(--display); font-weight: 800; letter-spacing: -.02em; text-wrap: balance; }' '$css' && grep -Fq 'h4, h5, h6 { text-wrap: balance; }' '$css'"
assert "the step detail is set in the body font" bash -c "grep -E '^\\.gc-fact \\{' '$css' | grep -Fq 'var(--text)'"
assert "the step detail avoids one word alone on its last line" bash -c "grep -E '^\\.gc-fact \\{' '$css' | grep -Eq 'text-wrap: (pretty|balance)'"
assert "the Fixed pill holds 'Fixed.' so copy and screen readers read the sentence whole" grep -Fq '<span class="gc-fix__tag">Fixed.</span><span> The agent' "$home"
assert "the video button has a fixed dark background in both themes" bash -c "grep -F '.video-embed__play, .video-embed__frame {' '$root/product.css' | grep -Fq 'background: #0D1B2A'"
assert "the docs 44 px rule matches the pagination links only, not the legal lines" bash -c "grep -Fq '.ay-footer .pagination-links a { display: inline-flex' '$root/docs-site/src/styles/docs.css' && ! grep -Eq '\\.ay-footer a[ ,{]' '$root/docs-site/src/styles/docs.css'"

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
    [ "$(sed -n '/class="ftr__legal"/,/<\/div>/p' "$f" | grep -c '^      <p>')" -eq 3 ] || { echo "    lines $f"; return 1; }
    # #337: the maintainer line is in each footer one time.
    [ "$(sed -n '/<footer/,/<\/footer>/p' "$f" | grep -Fc '<p>ApexYard is created and maintained by me2resh.</p>')" -eq 1 ] || { echo "    maintainer $f"; return 1; }
  done
  [ "$n" -ge 13 ]
}
assert "every site footer has the maintainer line and two legal lines" site_footers
assert "the docs footer has two legal lines with the dynamic version" bash -c "f='$root/docs-site/src/components/Footer.astro'; grep -Fq 'class=\"ay-footer__legal\"' \$f && grep -Fq '{source.repo} {source.tag}' \$f && grep -Fq '© 2026 ApexScript Ltd' \$f"
assert "footer link text never breaks across lines" bash -c "grep -Fq '.nw { white-space: nowrap; }' '$css' && grep -Fq '.ay-nw { white-space: nowrap; }' '$root/docs-site/src/styles/docs.css'"
assert "footer links keep one colour after a visit" bash -c "grep -Fq '.ftr__legal a:visited' '$css' && grep -Fq '.ay-footer__legal a:visited' '$root/docs-site/src/styles/docs.css'"

echo
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
