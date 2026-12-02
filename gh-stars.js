/* Star on GitHub (#216). Adds the live star count to each [data-gh-stars] link.
   The count comes from the public GitHub API, with no token. The link and its label are
   static HTML, so the button shows and works when the count cannot load: no script, a slow
   network (the request stops after STAR_TIMEOUT_MS), a rate limit, or any other error.
   The count is kept in sessionStorage for STAR_TTL_MS. Storage errors are ignored.
   If a Content-Security-Policy is added later, its connect-src must allow api.github.com. */
(function () {
  'use strict';

  var STAR_API = 'https://api.github.com/repos/me2resh/apexyard';
  var STAR_KEY = 'ay-gh-stars';
  var STAR_TIMEOUT_MS = 3000;
  var STAR_TTL_MS = 60 * 60 * 1000;

  // 950 -> "950", 1234 -> "1.2k", 12345 -> "12k".
  function format(n) {
    if (n < 1000) return String(n);
    var k = n / 1000;
    return (k < 10 ? (Math.floor(k * 10) / 10).toString() : String(Math.floor(k))) + 'k';
  }

  function valid(n) {
    return typeof n === 'number' && isFinite(n) && n >= 0 && Math.floor(n) === n;
  }

  function readCache(now) {
    try {
      var raw = window.sessionStorage.getItem(STAR_KEY);
      if (!raw) return null;
      var data = JSON.parse(raw);
      if (data && valid(data.n) && typeof data.t === 'number' && now - data.t < STAR_TTL_MS) return data.n;
    } catch (e) {}
    return null;
  }

  function writeCache(n, now) {
    try { window.sessionStorage.setItem(STAR_KEY, JSON.stringify({ n: n, t: now })); } catch (e) {}
  }

  // A screen reader reads "Star on GitHub, 1.2k stars".
  function show(links, n) {
    Array.prototype.forEach.call(links, function (a) {
      var out = a.querySelector('[data-gh-stars-count]');
      if (!out) return;
      out.textContent = '';
      var lead = document.createElement('span');
      lead.className = 'vh';
      lead.textContent = ', ';
      var hint = document.createElement('span');
      hint.className = 'vh';
      hint.textContent = n === 1 ? ' star' : ' stars';
      out.appendChild(lead);
      out.appendChild(document.createTextNode(format(n)));
      out.appendChild(hint);
      out.removeAttribute('aria-hidden');
      out.classList.remove('is-loading');
      out.hidden = false;
    });
  }

  // No count: remove the kept place. The button keeps its label and link.
  function hide(links) {
    Array.prototype.forEach.call(links, function (a) {
      var out = a.querySelector('[data-gh-stars-count]');
      if (out) out.hidden = true;
    });
  }

  function load(fetchFn, now) {
    var cached = readCache(now);
    if (cached !== null) return Promise.resolve(cached);
    if (typeof fetchFn !== 'function') return Promise.resolve(null);
    var ctrl = typeof AbortController === 'function' ? new AbortController() : null;
    var timer;
    return Promise.race([
      Promise.resolve().then(function () {
        return fetchFn(STAR_API, {
          headers: { Accept: 'application/vnd.github+json' },
          credentials: 'omit',
          signal: ctrl ? ctrl.signal : undefined
        });
      }).then(function (res) {
        if (!res || !res.ok) return null;
        return res.json();
      }).then(function (body) {
        var n = body ? body.stargazers_count : null;
        if (!valid(n)) return null;
        writeCache(n, now);
        return n;
      }),
      new Promise(function (resolve) {
        timer = setTimeout(function () {
          if (ctrl) ctrl.abort();
          resolve(null);
        }, STAR_TIMEOUT_MS);
      })
    ]).catch(function () {
      return null;
    }).then(function (n) {
      clearTimeout(timer);
      return n;
    });
  }

  var api = { format: format, load: load, show: show, hide: hide, STAR_API: STAR_API, STAR_KEY: STAR_KEY };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;

  if (typeof document === 'undefined') return;
  var links = document.querySelectorAll('[data-gh-stars]');
  if (!links.length) return;
  load(window.fetch ? window.fetch.bind(window) : null, Date.now()).then(function (n) {
    if (n !== null) show(links, n);
    else hide(links);
  });
}());
