/* Brief request form (#221). Reads window.APEXYARD_SITE from /site-config.js.
   product.js loads this file after site-config.js, on every page, and only when
   briefEndpoint is set. An empty briefEndpoint keeps the section hidden, adds no
   header key and sends no request.
   A valid https briefEndpoint adds the "Get the brief" key to every page header
   and shows the home page section. It also shows each [data-brief-item]
   element, for example the brief entry on the privacy page (#236).
   An empty briefEndpoint leaves those elements hidden. site.js measures the track again on the
   ay:sections event.
   The body holds three keys: email, page and website (the honeypot).
   No email address goes to analytics. */
(function () {
  'use strict';

  var TIMEOUT_MS = 10000;
  var MSG = {
    invalid: 'Enter a valid email address.',
    retry: 'We could not send the brief. Try again in a moment.',
    sending: 'Sending.',
    done: 'Thank you. We will email you the brief.'
  };

  function endpointOf(cfg) {
    var e = cfg && typeof cfg.briefEndpoint === 'string' ? cfg.briefEndpoint.trim() : '';
    return /^https:\/\/[^\s"'<>]+$/.test(e) ? e : '';
  }

  function buildBody(email, page, website) {
    return JSON.stringify({ email: email, page: page, website: website });
  }

  // Same rule as safeLink() in site-switches.js: an https URL or a path on this site.
  function safeLink(href) {
    if (typeof href !== 'string') return '';
    href = href.trim();
    if (href.indexOf('\\') !== -1) return '';
    if (/^https:\/\/[^\s"'<>]+$/.test(href)) return href;
    if (/^\/[^\s"'<>/][^\s"'<>]*$/.test(href) || href === '/') return href;
    return '';
  }

  // The rollout-help link shows only when topBarLink holds a safe URL.
  function helpLink(cfg) {
    return safeLink(cfg && cfg.topBarLink);
  }

  var KEY_HTML = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true" focusable="false">' +
    '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5M9 13h6M9 17h4"/></svg>' +
    '<span>Get the brief</span>';

  // The header key: left of the menu and theme buttons, on every page header.
  function addHeaderKey(doc, cfg) {
    if (!endpointOf(cfg)) return 0;
    var n = 0;
    Array.prototype.forEach.call(doc.querySelectorAll('.hdr__keys'), function (box) {
      if (box.querySelector('[data-brief-key]')) return;
      var a = doc.createElement('a');
      a.className = 'key key--primary key--sm';
      a.setAttribute('href', '/#make-the-case');
      a.setAttribute('data-brief-key', '');
      a.innerHTML = KEY_HTML;
      box.insertBefore(a, box.firstChild);
      n += 1;
    });
    return n;
  }

  // #236: text about the brief (the privacy entry) shows only with the form.
  function showItems(doc, cfg) {
    if (!endpointOf(cfg)) return 0;
    var n = 0;
    Array.prototype.forEach.call(doc.querySelectorAll('[data-brief-item]'), function (el) {
      el.hidden = false;
      n += 1;
    });
    return n;
  }

  function init(doc, win, cfg, fetchFn) {
    var section = doc.querySelector('[data-brief]');
    if (!section) return false;
    var endpoint = endpointOf(cfg);
    if (!endpoint) { section.hidden = true; return false; }

    var form = section.querySelector('#brief-form');
    var email = section.querySelector('#brief-email');
    var website = section.querySelector('#brief-website');
    var fieldBox = section.querySelector('[data-brief-field]');
    var err = section.querySelector('#brief-error');
    var submit = section.querySelector('[data-brief-submit]');
    var done = section.querySelector('#brief-done');
    var status = section.querySelector('#brief-status');
    var help = section.querySelector('[data-brief-help]');
    var helpAnchor = section.querySelector('[data-brief-help-link]');
    if (!form || !email || !website || !err || !submit || !done || !status) return false;

    function clearError() {
      err.hidden = true;
      err.textContent = '';
      email.removeAttribute('aria-invalid');
      if (fieldBox) fieldBox.classList.remove('has-err');
    }

    function fieldError() {
      err.textContent = MSG.invalid;
      err.hidden = false;
      email.setAttribute('aria-invalid', 'true');
      if (fieldBox) fieldBox.classList.add('has-err');
      status.textContent = MSG.invalid;
      email.focus();
    }

    function thankYou() {
      var link = helpLink(cfg);
      if (help && helpAnchor && link) {
        helpAnchor.setAttribute('href', link);
        help.hidden = false;
      }
      form.hidden = true;
      status.textContent = MSG.done;
      done.hidden = false;
      done.focus();
    }

    function sendEvent() {
      // An event name only. No field, so no email address.
      if (win.ayAnalyticsLoaded === true && typeof win.gtag === 'function') win.gtag('event', 'brief_request');
    }

    function finish() { submit.disabled = false; }

    form.addEventListener('submit', function (ev) {
      ev.preventDefault();
      clearError();
      var value = email.value.trim();
      if (!value || (typeof email.checkValidity === 'function' && !email.checkValidity())) { fieldError(); return; }
      submit.disabled = true;
      status.textContent = MSG.sending;
      var ctrl = typeof win.AbortController === 'function' ? new win.AbortController() : null;
      var timer = win.setTimeout(function () { if (ctrl) ctrl.abort(); }, TIMEOUT_MS);
      Promise.resolve().then(function () {
        return fetchFn(endpoint, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: buildBody(value, win.location.pathname, website.value),
          credentials: 'omit',
          signal: ctrl ? ctrl.signal : undefined
        });
      }).then(function (res) {
        win.clearTimeout(timer);
        if (res.status === 200 || res.status === 429) { sendEvent(); thankYou(); return; }
        finish();
        if (res.status === 400) fieldError();
        else status.textContent = MSG.retry;
      }, function () {
        win.clearTimeout(timer);
        finish();
        status.textContent = MSG.retry;
      });
    });

    section.hidden = false;
    // The rail and the moving marker skip a hidden section. Measure them again.
    if (typeof win.CustomEvent === 'function' && typeof doc.dispatchEvent === 'function') {
      doc.dispatchEvent(new win.CustomEvent('ay:sections'));
    }
    return true;
  }

  var api = { endpointOf: endpointOf, buildBody: buildBody, helpLink: helpLink, addHeaderKey: addHeaderKey, showItems: showItems, init: init };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (typeof document === 'undefined') return;
  var cfg = window.APEXYARD_SITE || {};
  addHeaderKey(document, cfg);
  showItems(document, cfg);
  init(document, window, cfg, function (u, o) { return window.fetch(u, o); });
}());
