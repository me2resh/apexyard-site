/* #341. Cookie consent and Google Analytics for the /docs pages.
   The contract is the one of the site: the stored choice is ay-consent in
   local storage, the property is the one in the gtag block of the *.html
   pages, and nothing goes to Google before Accept. product.js and that block
   hold the same rules for the site pages. Keep them in step.
   An external file from the same origin, so the security policy needs no
   new hash. */
(function () {
  'use strict';

  var KEY = 'ay-consent';
  var ID = 'G-G3EMR3CB02';
  var GA_OFF = 'ga-disable-' + ID;

  window.dataLayer = window.dataLayer || [];
  function gtag() { window.dataLayer.push(arguments); }

  function stored() {
    try { return localStorage.getItem(KEY); } catch (e) { return null; }
  }

  function allow() {
    window[GA_OFF] = false;
    if (window.ayAnalyticsLoaded) {
      gtag('consent', 'update', { analytics_storage: 'granted' });
      return;
    }
    window.ayAnalyticsLoaded = true;
    gtag('consent', 'default', {
      'ad_storage': 'denied',
      'ad_user_data': 'denied',
      'ad_personalization': 'denied',
      'analytics_storage': 'granted'
    });
    gtag('js', new Date());
    gtag('config', ID);
    var s = document.createElement('script');
    s.async = true;
    s.src = 'https://www.googletagmanager.com/gtag/js?id=' + ID;
    document.head.appendChild(s);
  }

  // A loaded tag cannot be unloaded. Stop it and turn analytics storage off.
  function stop() {
    window[GA_OFF] = true;
    if (window.ayAnalyticsLoaded) gtag('consent', 'update', { analytics_storage: 'denied' });
  }

  // Decline removes the Google Analytics cookies. The tag sets them on a
  // parent domain, so try the host and each parent.
  function dropCookies() {
    var parts = location.hostname.split('.');
    var domains = [''];
    for (var i = 0; i < parts.length - 1; i++) domains.push('; domain=.' + parts.slice(i).join('.'));
    ['_ga', '_ga_G3EMR3CB02'].forEach(function (name) {
      domains.forEach(function (domain) { document.cookie = name + '=; Max-Age=0; path=/' + domain; });
    });
  }

  // Drop each request to Google at the browser functions that the tag sends
  // with. All other requests pass through unchanged. Firefox does not apply a
  // policy from a meta tag to a fetch with keepalive, so the policy alone is
  // not enough.
  function toGoogle(target) {
    try {
      var host = new URL((target && target.url) || target, location.href).hostname;
      return /(^|\.)(google-analytics\.com|googletagmanager\.com|google\.com|doubleclick\.net)$/.test(host);
    } catch (e) { return false; }
  }
  function blockGoogle() {
    var fetch = window.fetch;
    if (fetch) {
      window.fetch = function (input) {
        return toGoogle(input) ? Promise.resolve(new Response(null, { status: 204 })) : fetch.apply(window, arguments);
      };
    }
    var nav = window.navigator;
    var beacon = nav && nav.sendBeacon;
    if (beacon) {
      nav.sendBeacon = function (url) { return toGoogle(url) ? true : beacon.apply(nav, arguments); };
    }
    var xhr = window.XMLHttpRequest && window.XMLHttpRequest.prototype;
    if (xhr) {
      var open = xhr.open;
      var send = xhr.send;
      xhr.open = function (method, url) {
        this.ayBlocked = toGoogle(url);
        return open.apply(this, arguments);
      };
      xhr.send = function () { if (!this.ayBlocked) return send.apply(this, arguments); };
    }
    var img = window.HTMLImageElement && window.HTMLImageElement.prototype;
    var src = img && Object.getOwnPropertyDescriptor(img, 'src');
    if (src) {
      Object.defineProperty(img, 'src', {
        configurable: true,
        enumerable: true,
        get: src.get,
        set: function (url) { if (!toGoogle(url)) src.set.call(this, url); }
      });
    }
  }

  // Decline on a page whose tag started (#341). The tag holds events and sends
  // them up to five seconds later, also with ga-disable set, and again when
  // the page closes, so a reload alone is not enough. The page first loses its
  // way to Google, then a new page replaces it. The new page adds no tag, so
  // there is no loop.
  var leaving = false;
  function leave(saved) {
    if (leaving || window.ayAnalyticsLoaded !== true) return;
    leaving = true;
    blockGoogle();
    // A second layer, for a way of sending that the functions above do not cover.
    var policy = document.createElement('meta');
    policy.httpEquiv = 'Content-Security-Policy';
    policy.content = "default-src 'none'";
    document.head.appendChild(policy);
    window[GA_OFF] = true;
    // Wait, so that the caller records the choice first.
    setTimeout(function () {
      // Storage can refuse the write. Do not keep an Accept for the new page.
      if (stored() === 'granted') { try { localStorage.removeItem(KEY); } catch (e) {} }
      if (saved) history.replaceState(Object.assign({}, history.state, { ayConsentSaved: saved }), '');
      location.reload();
    }, 0);
  }

  function el(tag, className, text) {
    var node = document.createElement(tag);
    if (className) node.className = className;
    if (text) node.textContent = text;
    return node;
  }

  function button(choice, label) {
    var b = el('button', 'ay-consent__btn', label);
    b.type = 'button';
    b.setAttribute('data-consent', choice);
    return b;
  }

  var banner = el('div', 'ay-consent');
  banner.id = 'consent';
  banner.hidden = true;
  banner.setAttribute('role', 'region');
  banner.setAttribute('aria-label', 'Cookie consent');
  banner.setAttribute('data-pagefind-ignore', '');
  var msg = el('p', 'ay-consent__msg', 'This site uses Google Analytics to count visits. There is no advertising and no cross-site tracking. ');
  var link = el('a', '', 'Privacy');
  link.href = '/privacy';
  msg.appendChild(link);
  msg.appendChild(document.createTextNode('.'));
  var actions = el('div', 'ay-consent__actions');
  actions.appendChild(button('denied', 'Decline'));
  actions.appendChild(button('granted', 'Accept'));
  banner.appendChild(msg);
  banner.appendChild(actions);

  // The banner is near the start of the body, so a keyboard reader finds it
  // after the skip link and before the long side menu.
  var skip = document.querySelector('a[href="#_top"]');
  document.body.insertBefore(banner, skip ? skip.nextSibling : document.body.firstChild);

  // While the banner shows, the page keeps a focused element above it.
  function pad() {
    var root = document.documentElement.style;
    var h = banner.hidden ? 0 : banner.offsetHeight;
    root.setProperty('--ay-consent-height', h + 'px');
    root.scrollPaddingBottom = h ? (h + 16) + 'px' : '';
  }

  function show(visible) {
    banner.hidden = !visible;
    pad();
  }

  // Read the stored choice and apply it.
  function sync() {
    var choice = stored();
    if (choice === 'denied') leave();
    if (choice === 'granted') allow();
    else stop();
    if (choice === 'denied') dropCookies();
    show(choice !== 'granted' && choice !== 'denied');
  }

  var opener = null;
  function record(choice) {
    try { localStorage.setItem(KEY, choice); } catch (e) {}
    if (choice === 'granted') {
      allow();
    } else {
      leave(opener ? 'reopen' : 'banner');
      stop();
      dropCookies();
    }
    show(false);
    if (opener) opener.focus();
    opener = null;
  }

  banner.addEventListener('click', function (e) {
    var b = e.target.closest('[data-consent]');
    if (b) record(b.getAttribute('data-consent'));
  });
  // Escape declines only from inside the banner. In the docs, Escape also
  // closes search and the menu, and that must not store a choice.
  banner.addEventListener('keydown', function (e) {
    if (e.key === 'Escape') record('denied');
  });

  // Change your cookie choice: clear the stored choice and ask again.
  Array.prototype.forEach.call(document.querySelectorAll('[data-consent-reopen]'), function (btn) {
    btn.hidden = false;
    btn.addEventListener('click', function () {
      try { localStorage.removeItem(KEY); } catch (e) {}
      opener = btn;
      stop();
      show(true);
      banner.querySelector('[data-consent]').focus();
    });
  });

  // The choice can change in another tab, or on another page before the
  // reader presses Back.
  window.addEventListener('storage', function (e) {
    if (e.key === KEY || e.key === null) sync();
  });
  window.addEventListener('pageshow', function (e) {
    if (e.persisted) sync();
  });
  window.addEventListener('resize', pad);
  window.addEventListener('load', pad);

  // After that reload: say that the choice is saved. Put the focus back on the
  // cookie button when the reader used it.
  var saved = history.state && history.state.ayConsentSaved;
  if (saved) {
    var rest = Object.assign({}, history.state);
    delete rest.ayConsentSaved;
    history.replaceState(rest, '');
  }
  // A person can accept while the reload runs. Then there is no Decline to report.
  if (saved && stored() === 'denied') {
    var status = document.createElement('p');
    status.className = 'sr-only';
    status.setAttribute('role', 'status');
    document.body.appendChild(status);
    // Wait, so that a screen reader reads the text as a change.
    setTimeout(function () {
      if (stored() !== 'denied') return;
      status.textContent = 'Your choice is saved: Decline.';
      var again = document.querySelector('[data-consent-reopen]');
      if (saved === 'reopen' && again) again.focus();
    }, 500);
  }

  sync();
})();
