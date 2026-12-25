/* ApexYard product pages (#102): nav, install tabs,
   copy buttons, claim state attributes, mail links, cookie consent, and redirects for the old
   home-page anchors that now live on /docs. No dependencies. */
(function () {
  'use strict';

  // The Google tag loads only after Accept (#154). Before that, send nothing,
  // so no event waits in dataLayer to be replayed after consent.
  function analyticsOn() {
    return window.ayAnalyticsLoaded === true && typeof window.gtag === 'function';
  }
  function track(name) {
    if (analyticsOn()) window.gtag('event', name);
  }

  // Old home-page anchors moved to /docs. Keep shared links working.
  var moved = ['what-you-get', 'who-this-is-for', 'gate-replay', 'the-rules',
    'terminal-demo', 'examples', 'in-the-box', 'commercial', 'alternative',
    'paths', 'demo'];
  var hash = (location.hash || '').slice(1);
  if (document.body.hasAttribute('data-home') && hash && moved.indexOf(hash) !== -1 &&
      !document.getElementById(hash)) {
    var toPricing = hash === 'paths' || hash === 'commercial' || hash === 'demo';
    var pricingOn = document.querySelector('a[href="/pricing"]');
    location.replace(toPricing && pricingOn ? '/pricing' : '/docs#' + hash);
    return;
  }

  // Claims set a data attribute only. No state renders a visible label.
  // data-claim-off replaces the element's text when the claim is not live.
  var claims = window.APEXYARD_CLAIMS || {};
  document.querySelectorAll('[data-claim]').forEach(function (el) {
    var state = claims[el.getAttribute('data-claim')];
    if (state === 'live' || state === 'coming') {
      el.setAttribute('data-claim-state', state);
    }
    if (el.hasAttribute('data-claim-off') && state !== 'live') {
      el.textContent = el.getAttribute('data-claim-off');
    }
  });

  // Theme toggle. The page is light until the visitor picks the dark theme (#302).
  // The head script sets data-theme before paint. The choice is kept in
  // localStorage when it is available.
  var themeBtn = document.querySelector('[data-theme-toggle]');
  if (themeBtn && window.matchMedia) {
    var docEl = document.documentElement;
    var dark = window.matchMedia('(prefers-color-scheme: dark)');
    var current = function () {
      return docEl.getAttribute('data-theme') === 'dark' ? 'dark' : 'light';
    };
    var sync = function () { themeBtn.setAttribute('aria-pressed', current() === 'dark' ? 'true' : 'false'); };
    themeBtn.addEventListener('click', function () {
      var next = current() === 'dark' ? 'light' : 'dark';
      docEl.setAttribute('data-theme', next);
      try { localStorage.setItem('ay-theme', next); } catch (e) {}
      sync();
    });
    if (dark.addEventListener) dark.addEventListener('change', sync);
    sync();
    themeBtn.hidden = false;
  }

  // Product menu (disclosure pattern). Without JS the list stays open.
  var menuBtn = document.querySelector('.site-nav__menu');
  var menu = document.getElementById('product-menu');
  if (menuBtn && menu) {
    var setMenu = function (open) {
      menuBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
      menu.hidden = !open;
    };
    setMenu(false);
    document.documentElement.classList.add('has-menu');
    menuBtn.addEventListener('click', function () {
      setMenu(menuBtn.getAttribute('aria-expanded') !== 'true');
    });
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && menuBtn.getAttribute('aria-expanded') === 'true') {
        setMenu(false);
        menuBtn.focus();
        e.stopImmediatePropagation(); // a second Escape closes the mobile nav
      }
    });
    document.addEventListener('click', function (e) {
      if (!menu.hidden && !menuBtn.contains(e.target) && !menu.contains(e.target)) setMenu(false);
    });
    menu.addEventListener('focusout', function (e) {
      if (window.matchMedia('(min-width: 980px)').matches && e.relatedTarget &&
          !menu.contains(e.relatedTarget) && e.relatedTarget !== menuBtn) setMenu(false);
    });
  }

  // Mobile nav toggle.
  var toggle = document.querySelector('.nav-toggle');
  var nav = document.getElementById('site-nav');
  if (toggle && nav) {
    toggle.addEventListener('click', function () {
      var open = nav.classList.toggle('is-open');
      toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && nav.classList.contains('is-open')) {
        nav.classList.remove('is-open');
        toggle.setAttribute('aria-expanded', 'false');
        toggle.focus();
      }
    });
  }

  // Copy buttons.
  function copy(text, btn, status) {
    function done() {
      var prev = btn.textContent;
      btn.textContent = 'Copied';
      setTimeout(function () { btn.textContent = prev; }, 1500);
      if (status) status.textContent = 'Copied to the clipboard.';
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(done, function () {});
    }
  }
  // data-copy-status and data-copy-event are optional (#224). A button with
  // no data-copy-event sends no event. Each install button names its own (#341).
  document.querySelectorAll('[data-copy-target]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var el = document.getElementById(btn.getAttribute('data-copy-target'));
      if (!el) return;
      var event = btn.getAttribute('data-copy-event');
      if (event) track(event);
      copy(el.textContent || '', btn,
        document.getElementById(btn.getAttribute('data-copy-status') || 'tabs-status'));
    });
  });

  // Home questions (#224): disclosure buttons, one answer open at a time.
  // The page ships every answer open, so without scripts all text shows.
  document.querySelectorAll('[data-faq]').forEach(function (list) {
    var btns = Array.prototype.slice.call(list.querySelectorAll('button[aria-controls]'));
    function setOpen(btn, open) {
      btn.setAttribute('aria-expanded', open ? 'true' : 'false');
      var panel = document.getElementById(btn.getAttribute('aria-controls'));
      if (panel) panel.hidden = !open;
    }
    btns.forEach(function (btn) {
      setOpen(btn, false);
      btn.addEventListener('click', function () {
        var open = btn.getAttribute('aria-expanded') !== 'true';
        btns.forEach(function (other) { setOpen(other, other === btn && open); });
      });
    });
  });

  // Tabs (WAI-ARIA tabs pattern).
  document.querySelectorAll('[data-tabs]').forEach(function (root) {
    var tabs = Array.prototype.slice.call(root.querySelectorAll('[role="tab"]'));
    var panels = Array.prototype.slice.call(root.querySelectorAll('[role="tabpanel"]'));
    function select(tab, focus) {
      tabs.forEach(function (t) {
        var on = t === tab;
        t.setAttribute('aria-selected', on ? 'true' : 'false');
        t.tabIndex = on ? 0 : -1;
      });
      panels.forEach(function (p) {
        if (p.id === tab.getAttribute('aria-controls')) p.removeAttribute('hidden');
        else p.setAttribute('hidden', '');
      });
      if (focus) tab.focus();
    }
    var initial = tabs.find(function (tab) { return tab.getAttribute('aria-selected') === 'true'; });
    if (initial) select(initial, false);
    tabs.forEach(function (tab, i) {
      tab.addEventListener('click', function () { select(tab, false); });
      tab.addEventListener('keydown', function (e) {
        var next = -1;
        if (e.key === 'ArrowRight') next = (i + 1) % tabs.length;
        else if (e.key === 'ArrowLeft') next = (i - 1 + tabs.length) % tabs.length;
        else if (e.key === 'Home') next = 0;
        else if (e.key === 'End') next = tabs.length - 1;
        if (next < 0) return;
        e.preventDefault();
        select(tabs[next], true);
      });
    });
  });

  // Mail links: the address is assembled here, so the HTML holds no address.
  document.querySelectorAll('.mailto-cta').forEach(function (a) {
    var u = a.getAttribute('data-u');
    var d = a.getAttribute('data-d');
    if (!u || !d) return;
    a.setAttribute('href', 'mail' + 'to:' + encodeURIComponent(u) + '@' + encodeURIComponent(d) +
      '?subject=' + encodeURIComponent(a.getAttribute('data-s') || 'ApexYard Team'));
    // site-switches.js removes mailto-cta when topBarLink points the link elsewhere.
    a.addEventListener('click', function () { if (a.classList.contains('mailto-cta')) track('mailto_click'); });
  });

  // Cookie consent (same contract as the other pages, #399).
  var KEY = 'ay-consent';
  var GA_OFF = 'ga-disable-G-G3EMR3CB02';
  var banner = document.getElementById('consent');
  if (banner) {
    var read = function () {
      try { return localStorage.getItem(KEY); } catch (e) { return null; }
    };
    var stored = read();
    // Decline removes the Google Analytics cookies (#341). The tag sets them
    // on a parent domain, so try the host and each parent.
    var dropCookies = function () {
      var parts = location.hostname.split('.');
      var domains = [''];
      for (var i = 0; i < parts.length - 1; i++) domains.push('; domain=.' + parts.slice(i).join('.'));
      ['_ga', '_ga_G3EMR3CB02'].forEach(function (name) {
        domains.forEach(function (domain) { document.cookie = name + '=; Max-Age=0; path=/' + domain; });
      });
    };
    if (stored === 'denied') dropCookies();
    // #236 (WCAG 2.4.11): while the banner shows, the page keeps a focused
    // element above it. Space for the banner plus 16px. The body padding lets
    // the last links at the foot of the page scroll above the banner too.
    var pad = function () {
      document.documentElement.style.scrollPaddingBottom = banner.hidden ? '' : (banner.offsetHeight + 16) + 'px';
      document.body.style.paddingBottom = banner.hidden ? '' : banner.offsetHeight + 'px';
    };
    if (stored !== 'granted' && stored !== 'denied') banner.hidden = false;
    pad();
    window.addEventListener('resize', pad);
    window.addEventListener('load', pad);
    var apply = function (choice) {
      // ga-disable stops a loaded tag from sending anything after Decline.
      if (choice === 'granted') {
        window[GA_OFF] = false;
        if (analyticsOn()) {
          window.gtag('consent', 'update', { analytics_storage: 'granted' });
        } else if (typeof window.ayLoadAnalytics === 'function') {
          window.ayLoadAnalytics();
        }
      } else if (choice === 'denied') {
        // A loaded tag cannot be unloaded. Stop it and turn analytics storage off.
        window[GA_OFF] = true;
        if (analyticsOn()) window.gtag('consent', 'update', { analytics_storage: 'denied' });
        dropCookies();
      }
    };
    var record = function (choice) {
      if (banner.hidden) return;
      try { localStorage.setItem(KEY, choice); } catch (e) {}
      apply(choice);
      banner.hidden = true;
      pad();
    };
    // Some pages also record the choice in an inline script, which runs first
    // and hides the banner. Remove the cookies for that path too.
    var forget = function () { if (read() === 'denied') dropCookies(); };
    banner.addEventListener('click', function (e) {
      var b = e.target.closest('[data-consent]');
      if (!b) return;
      record(b.getAttribute('data-consent'));
      forget();
    });
    document.addEventListener('keydown', function (e) {
      if (e.key !== 'Escape') return;
      if (!banner.hidden) record('denied');
      forget();
    });
    // The choice can change in another tab, or on another page before the
    // reader presses Back (#341). Read it again and apply it.
    var sync = function () {
      var choice = read();
      var chosen = choice === 'granted' || choice === 'denied';
      if (chosen) {
        apply(choice);
      } else {
        window[GA_OFF] = true;
        if (analyticsOn()) window.gtag('consent', 'update', { analytics_storage: 'denied' });
      }
      banner.hidden = chosen;
      pad();
    };
    window.addEventListener('storage', function (e) {
      if (e.key === KEY || e.key === null) sync();
    });
    window.addEventListener('pageshow', function (e) {
      if (e.persisted) sync();
    });
    // Change your cookie choice (#154): withdrawing is as easy as giving consent.
    // Clear the stored choice, turn analytics storage off if the tag loaded,
    // and show the banner again.
    document.querySelectorAll('[data-consent-reopen]').forEach(function (btn) {
      btn.hidden = false;
      btn.addEventListener('click', function () {
        try { localStorage.removeItem(KEY); } catch (e) {}
        window[GA_OFF] = true;
        if (analyticsOn()) {
          window.gtag('consent', 'update', { analytics_storage: 'denied' });
        }
        banner.hidden = false;
        pad();
        var first = banner.querySelector('[data-consent]');
        if (first) first.focus();
      });
    });
  }
})();

// Site flag and waitlist (#122), and the site switches (#216). The files load in order, config first.
(function () {
  var files = ['/site-config.js', '/waitlist.js', '/site-switches.js'];
  function add(src) {
    var s = document.createElement('script');
    s.src = src;
    s.async = false;
    document.head.appendChild(s);
    return s;
  }
  var config = add(files[0]);
  // The brief form and its header key (#221) load on every page, but only when
  // site-config.js sets briefEndpoint. An empty value downloads nothing more.
  config.addEventListener('load', function () {
    var c = window.APEXYARD_SITE || {};
    if (typeof c.briefEndpoint === 'string' && c.briefEndpoint.trim()) add('/brief-form.js');
  });
  files.slice(1).forEach(add);
})();

// staging.apexyard.ai is SITE_DOMAIN in .github/workflows/deploy-staging-v2.yml; production excludes staging-only.js (AgDR-0011).
(function () {
  if (location.hostname === 'staging.apexyard.ai') {
    var s = document.createElement('script');
    s.src = '/staging-only.js';
    s.defer = true;
    document.head.appendChild(s);
  }
})();
