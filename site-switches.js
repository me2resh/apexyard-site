/* Site switches (#216). Reads window.APEXYARD_SITE from /site-config.js.
   product.js loads this file after site-config.js and waitlist.js.

   topBarLink    Empty: the top-bar button keeps the booking link (switch off).
                 A URL: the top-bar button on every page points there. The label stays.
   creatorVideo  Empty id: the creator page keeps its empty state and loads no player.
                 A video id: the Examples section shows a title and a thumbnail. The player
                 loads from the privacy-enhanced (no-cookie) domain only after a click.
                 If a Content-Security-Policy is added later, frame-src must allow
                 www.youtube-nocookie.com and img-src must allow i.ytimg.com.
                 Before you set an id, add the video host to "Who receives your data"
                 in privacy.html: the thumbnail and the player send the visitor's
                 IP address to the host. */
(function () {
  'use strict';

  var PLAYER = 'https://www.youtube-nocookie.com/embed/';
  var THUMB = 'https://i.ytimg.com/vi/';

  // Only an https URL or a path on this site. Anything else keeps the booking link.
  function safeLink(href) {
    if (typeof href !== 'string') return '';
    href = href.trim();
    // A backslash can turn a path into another host (/\host), so refuse it anywhere.
    if (href.indexOf('\\') !== -1) return '';
    if (/^https:\/\/[^\s"'<>]+$/.test(href)) return href;
    if (/^\/[^\s"'<>/][^\s"'<>]*$/.test(href) || href === '/') return href;
    return '';
  }

  // Same contract as track() in product.js: send nothing until analytics is loaded.
  function track(name) {
    if (typeof window !== 'undefined' && window.ayAnalyticsLoaded === true && typeof window.gtag === 'function') window.gtag('event', name);
  }

  function applyTopBar(anchors, href) {
    var target = safeLink(href);
    if (!target) return false;
    Array.prototype.forEach.call(anchors, function (a) {
      // product.js counts a click as mailto_click only while the link has mailto-cta.
      a.classList.remove('mailto-cta');
      a.addEventListener('click', function () { track('topbar_link_click'); });
      a.removeAttribute('data-u');
      a.removeAttribute('data-d');
      a.removeAttribute('data-s');
      a.setAttribute('href', target);
    });
    return true;
  }

  function videoId(video) {
    var id = video && typeof video.id === 'string' ? video.id.trim() : '';
    return /^[A-Za-z0-9_-]{6,20}$/.test(id) ? id : '';
  }

  function playerSrc(id) {
    return PLAYER + encodeURIComponent(id) + '?autoplay=1&rel=0';
  }

  function thumbSrc(id) {
    return THUMB + encodeURIComponent(id) + '/hqdefault.jpg';
  }

  // Show the facade: a title and a thumbnail. Load the player only after a click.
  function applyVideo(root, video, doc) {
    var id = videoId(video);
    if (!root || !id) return false;
    var title = video && typeof video.title === 'string' && video.title.trim() ? video.title.trim() : 'A video about ApexYard';
    var play = root.querySelector('[data-video-play]');
    var thumb = root.querySelector('[data-video-thumb]');
    var label = root.querySelector('[data-video-title]');
    if (!play || !thumb || !label) return false;
    label.textContent = title;
    play.setAttribute('aria-label', 'Play the video: ' + title);
    thumb.setAttribute('src', thumbSrc(id));
    play.addEventListener('click', function () {
      var frame = doc.createElement('iframe');
      frame.className = 'video-embed__frame';
      frame.setAttribute('src', playerSrc(id));
      frame.setAttribute('title', title);
      frame.setAttribute('allow', 'autoplay; encrypted-media; picture-in-picture; fullscreen');
      frame.setAttribute('allowfullscreen', '');
      frame.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
      frame.setAttribute('sandbox', 'allow-scripts allow-same-origin allow-presentation');
      play.parentNode.replaceChild(frame, play);
      frame.focus();
    });
    root.hidden = false;
    var empty = doc.querySelectorAll('[data-video-empty]');
    Array.prototype.forEach.call(empty, function (el) { el.hidden = true; });
    return true;
  }

  var api = { safeLink: safeLink, applyTopBar: applyTopBar, videoId: videoId, playerSrc: playerSrc, thumbSrc: thumbSrc, applyVideo: applyVideo };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (typeof document === 'undefined') return;

  var cfg = window.APEXYARD_SITE || {};
  applyTopBar(document.querySelectorAll('.hdr__keys .mailto-cta'), cfg.topBarLink);
  applyVideo(document.querySelector('[data-video-embed]'), cfg.creatorVideo, document);
}());
