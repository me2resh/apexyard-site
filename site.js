/* ApexYard, variation 1: Interlock.
   Nav, tabs, copy, consent, the track marker and the Home interlock.
   Every page reads complete with this file absent. */
(function () {
  'use strict';

  var reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };

  /* Pull request routes: filters and selection. */
  $$('.cloud').forEach(function (root) {
    var routes = $$('button[data-route]', root);
    if (!routes.length) return;
    var details = $$('[data-detail]', root);
    var filters = $$('[data-rfilter]', root);
    var empty = $('[data-rempty]', root);
    var pick = function (i) {
      routes.forEach(function (r) { r.setAttribute('aria-pressed', r.getAttribute('data-route') === String(i) ? 'true' : 'false'); });
      details.forEach(function (d) { d.hidden = d.getAttribute('data-detail') !== String(i); });
    };
    routes.forEach(function (r) {
      r.disabled = false;
      r.addEventListener('click', function () { pick(r.getAttribute('data-route')); });
    });
    filters.forEach(function (f) {
      f.disabled = false;
      f.addEventListener('click', function () {
        var key = f.getAttribute('data-rfilter');
        filters.forEach(function (o) { o.setAttribute('aria-pressed', o === f ? 'true' : 'false'); });
        var shown = routes.filter(function (r) {
          var on = key === 'all' || r.getAttribute('data-filter') === key;
          r.hidden = !on;
          return on;
        });
        empty.hidden = shown.length > 0;
        $('[data-rempty-d]', root).hidden = shown.length > 0;
        if (shown.length) pick(shown[0].getAttribute('data-route'));
        else details.forEach(function (d) { d.hidden = true; });
      });
    });
  });

  /* Review sizes: each key sets its route. */
  $$('[data-sizes]').forEach(function (root) {
    var rows = $$('[data-size]', root);
    rows.forEach(function (row) {
      var k = $('.size__key', row);
      k.disabled = false;
      k.addEventListener('click', function () {
        rows.forEach(function (r) {
          var on = r === row;
          r.classList.toggle('is-on', on);
          $('.size__key', r).setAttribute('aria-pressed', on ? 'true' : 'false');
        });
      });
    });
  });

  /* Pricing on phones: one plan at a time. */
  var pkeys = $('[data-pkeys]');
  if (pkeys) {
    var tables = $$('[data-pt]');
    var showPlan = function (p) {
      tables.forEach(function (t) { t.setAttribute('data-show', p); });
      $$('[data-pkey]', pkeys).forEach(function (k) { k.setAttribute('aria-pressed', k.getAttribute('data-pkey') === p ? 'true' : 'false'); });
    };
    pkeys.hidden = false;
    $$('[data-pkey]', pkeys).forEach(function (k) {
      k.addEventListener('click', function () { showPlan(k.getAttribute('data-pkey')); });
    });
    showPlan('Team');
  }

  /* Skills filter */
  var find = $('[data-skill-find]');
  if (find) {
    var input = $('#skill-filter');
    var count = $('[data-skill-count]');
    var all = $$('.skill');
    var groups = $$('.skills-sec');
    var none = document.createElement('p');
    none.className = 'skfind__none';
    find.hidden = false;
    var runFilter = function () {
      var q = input.value.trim().toLowerCase();
      var n = 0;
      all.forEach(function (s) {
        var on = !q || s.textContent.toLowerCase().indexOf(q) !== -1;
        s.hidden = !on;
        if (on) n += 1;
      });
      groups.forEach(function (g) {
        var c = $$('.skill', g).filter(function (s) { return !s.hidden; }).length;
        var b = $('.skg__count b', g);
        if (b) b.textContent = c;
        g.classList.toggle('is-empty', c === 0);
      });
      count.textContent = n + ' of ' + all.length + ' skills' + (n ? '' : '. No skill matches. Clear the filter or try another word.');
    };
    input.addEventListener('input', runFilter);
  }

  /* Track: read the real positions of rails and joins, then run one marker. */
  var secs = $$('.sec');
  var lit = null;
  var litPath = null;
  var marker = null;
  var pts = [];
  var cum = [];
  var total = 0;
  var stops = [];
  var heroStops = [];
  var heroEnd = 0;
  var heroPivot = -1;
  var heroAt = 0;
  var heroBottom = 0;
  var bands = [];
  var litFrom = 0;
  var litLen = 0;
  var held = false;
  var cur = 0;
  var target = 0;
  var raf = 0;
  var phone = window.matchMedia('(max-width: 1023px)');

  function docY(el) { return el.getBoundingClientRect().top + window.scrollY; }
  function docX(el) { return el.getBoundingClientRect().left + window.scrollX; }
  function midX(el) { return docX(el) + el.getBoundingClientRect().width / 2; }
  function midY(el) { return docY(el) + el.getBoundingClientRect().height / 2; }

  function measure() {
    pts = [];
    stops = [];
    heroStops = [];
    heroPivot = -1;
    var hero = $('[data-interlock]');
    if (!secs.length) return;
    var push = function (x, y) { pts.push([x, y]); };
    if (hero) {
      var conds = $$('.cond', hero);
      var sigs = conds.map(function (c) { return $('.cond__sig', c); });
      var blade = $('.jn__blade', hero);
      var bladeY = docY($('.jn', hero));
      var mainY = midY($('.plan__main', hero));
      var horizontal = !phone.matches;
      var sig0 = sigs[0];
      if (horizontal) {
        push(docX(sig0) - 46, bladeY);
        heroStops.push(pts.length - 1);
        for (var i = 1; i < sigs.length; i += 1) {
          push(docX(sigs[i]) - 46, bladeY);
          heroStops.push(pts.length - 1);
        }
        var pivot = docX($('.jn', hero)) + parseFloat(getComputedStyle(blade).left);
        push(pivot - 44, bladeY);
        heroStops.push(pts.length - 1);
        push(pivot, bladeY);
        heroPivot = pts.length - 1;
        var gy = bladeY - mainY;
        push(pivot + gy, mainY);
        push(pivot + gy + 44, mainY);
        heroStops.push(pts.length - 1);
      } else {
        var bx = midX(sig0);
        push(bx, midY(sig0) - 32);
        heroStops.push(pts.length - 1);
        for (var j = 1; j < sigs.length; j += 1) {
          push(bx, midY(sigs[j]) - 32);
          heroStops.push(pts.length - 1);
        }
        var jy = docY($('.jn', hero));
        push(bx, jy - 20);
        heroStops.push(pts.length - 1);
        var pivotY = jy;
        push(bx, pivotY);
        heroPivot = pts.length - 1;
        var mx = midX($('.plan__main', hero));
        push(mx, pivotY + (bx - mx));
        heroStops.push(pts.length - 1);
      }
      var exit = $('.plan__exit', hero);
      if (exit && horizontal) {
        var ex = exit.getBoundingClientRect();
        var rx = ex.right + window.scrollX - 3;
        push(rx - 24, mainY);
        push(rx, mainY + 24);
      }
    }
    /* #221: a section that is hidden (the hidden attribute or display:none)
       has no box. It measures as 0x0 at the page origin, so leave it out. */
    var shown = secs.filter(function (s) { return s.getClientRects().length > 0; });
    shown.forEach(function (s, idx) {
      var rail = $(':scope > .rail', s);
      var rr = rail.getBoundingClientRect();
      var x = rr.left + rr.width / 2 + window.scrollX;
      var top = docY(s);
      var bot = rr.bottom + window.scrollY;
      var join = $(':scope > .join', s);
      if (join && pts.length) {
        var jr = join.getBoundingClientRect();
        var k = jr.height / 64;
        var px = pts[pts.length - 1][0];
        var dir = x > px ? 1 : -1;
        /* #178: a section with a top border puts its join below the section edge. Follow the join. */
        if (jr.height) top = jr.top + window.scrollY;
        push(px, top);
        push(px, top + 8 * k);
        push(px + dir * 24 * k, top + 32 * k);
        push(x - dir * 24 * k, top + 32 * k);
        push(x, top + 56 * k);
        push(x, top + 64 * k);
      } else if (idx === 0) {
        push(x, top + 8);
      } else {
        push(x, top);
      }
      push(x, bot);
      var stn = $$('.stn', s);
      stn.forEach(function (n) { stops.push({ el: n, sec: s, x: x, y: midY(n) }); });
    });
    var term = $('[data-terminal] .key--end');
    if (term) {
      var last = pts[pts.length - 1];
      var kr = term.getBoundingClientRect();
      push(kr.right + window.scrollX + 18, last[1]);
    }
    bands = shown.map(function (s) {
      var r = s.getBoundingClientRect();
      return { top: r.top + window.scrollY, bottom: r.bottom + window.scrollY, dark: s.classList.contains('t-dark') };
    });
    heroBottom = hero ? hero.getBoundingClientRect().bottom + window.scrollY : 0;
    cum = arcCum(pts);
    total = cum[cum.length - 1];
    heroStops = heroStops.map(function (i) { return cum[i]; });
    heroEnd = heroStops.length ? heroStops[heroStops.length - 1] : 0;
    stops.forEach(function (s) {
      for (var i = 1; i < pts.length; i += 1) {
        if (pts[i][0] === s.x && pts[i - 1][0] === s.x && pts[i - 1][1] <= s.y && pts[i][1] >= s.y) {
          s.len = cum[i - 1] + (s.y - pts[i - 1][1]);
          break;
        }
      }
      if (s.len === undefined) s.len = 0;
    });
    litFrom = heroPivot >= 0 ? cum[heroPivot] : 0;
    var d = pts.slice(Math.max(heroPivot, 0)).map(function (p, i) { return (i ? 'L' : 'M') + p[0].toFixed(1) + ' ' + p[1].toFixed(1); }).join(' ');
    if (litPath) {
      lit.style.height = '0px';
      var W = document.documentElement.clientWidth;
      var H = document.documentElement.scrollHeight;
      litPath.setAttribute('d', d);
      lit.style.height = H + 'px';
      lit.setAttribute('viewBox', '0 0 ' + W + ' ' + H);
      litLen = litPath.getTotalLength();
      litPath.style.strokeDasharray = litLen + ' ' + (litLen + 10);
      litPath.style.strokeWidth = getComputedStyle(document.documentElement).getPropertyValue('--t').trim();
    }
  }

  function pointAt(len) {
    var i = 1;
    while (i < cum.length - 1 && cum[i] < len) i += 1;
    var a = pts[i - 1];
    var b = pts[i];
    var span = cum[i] - cum[i - 1] || 1;
    var t = Math.min(1, Math.max(0, (len - cum[i - 1]) / span));
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  }

  /* #212 (owner decision, 22 Nov 2026): the marker stays inside the viewport,
     in a comfortable band, from the moment the line's first point appears to
     the page bottom. #208 mapped progress to ARC LENGTH, and the long
     horizontal runs left the marker below the fold. The rule follows the
     line's VERTICAL position:
     1. p is 0 when the first point reaches the viewport bottom
        (scrollY === lineTop - vh, or 0 if the line shows at load) and 1 at
        the page bottom, clamped to [0, 1].
     2. Target y = sy + f(p) * vh, clamped to the line's y extent. f starts at
        f0 (1, or lineTop / vh when the line shows at load), eases down to 0.55
        (smoothstep, slow enough that y never moves back: the drop takes at
        least 1.5 * drop * vh / span of p, capped at 0.4), holds 0.55, then
        eases to e = (lineBottom - (scrollHeight - vh)) / vh so y equals
        lineBottom at the page bottom.
     3. y maps onto the path through "scroll cost": vertical length counts
        1:1, horizontal length counts a small weight (HORIZ_COST, lowered so
        all horizontal cost together stays under DRIFT of a viewport height).
        So each horizontal run takes a short scroll stretch and is not jumped.
     4. Safety net: the length is clamped between the first point at or below
        the viewport top and the last point at or above the viewport bottom.
        Both bounds rise with scrollY, so the result stays monotone.
     markerLen is the pure part (no DOM): it takes the measured points and
     returns the arc length (same metric as cum) where the marker sits. */
  var HORIZ_COST = 0.15;
  var DRIFT = 0.25;
  var BAND = 0.55;
  var HEADER = 67; /* sticky header height on desktop (60 on phones); z-index 60 above the marker */

  function ease(t) { t = Math.min(1, Math.max(0, t)); return t * t * (3 - 2 * t); }

  function arcCum(p) {
    var c = [0];
    for (var n = 1; n < p.length; n += 1) {
      var dx = Math.abs(p[n][0] - p[n - 1][0]);
      var dy = Math.abs(p[n][1] - p[n - 1][1]);
      c.push(c[n - 1] + dx + dy - Math.min(dx, dy) * .586);
    }
    return c;
  }

  function markerLen(vh, sy, scrollHeight, points) {
    if (!points || points.length < 2) return 0;
    var c = arcCum(points);
    var n = points.length;
    var all = c[n - 1];
    var lineTop = points[0][1];
    var lineBottom = points[n - 1][1];
    var start = Math.max(0, lineTop - vh);
    var span = scrollHeight - vh - start;
    var p = span > 0 ? (sy - start) / span : 1;
    if (p < 0) p = 0;
    if (p > 1) p = 1;
    var f0 = Math.min(1, lineTop / vh);
    var e = Math.min(1, (lineBottom - (scrollHeight - vh)) / vh);
    var m = BAND;
    var d1 = span > 0 ? Math.min(0.4, 1.5 * Math.abs(f0 - m) * vh / span * 1.05) : 0;
    var d2 = span > 0 ? Math.min(0.4, 1.5 * Math.abs(m - e) * vh / span * 1.05) : 0;
    var f = m;
    if (d1 > 0 && p < d1) f = f0 + (m - f0) * ease(p / d1);
    if (p > 1 - d2) f = m + (e - m) * ease((p - (1 - d2)) / d2);
    else if (p >= 1) f = e;
    var yT = Math.min(lineBottom, Math.max(lineTop, sy + f * vh));
    /* Target-y axis: Yv[i] is the target y at which the marker reaches
       vertex i. A horizontal run at y_k (dy === 0) takes the target range
       [y_k - h, y_k], h = hw * length, so the marker sweeps the run just
       BEFORE the target reaches y_k: it is never above the target. */
    var horiz = 0;
    for (var h = 1; h < n; h += 1) {
      if (points[h][1] === points[h - 1][1]) horiz += Math.abs(points[h][0] - points[h - 1][0]);
    }
    var hw = Math.min(HORIZ_COST, horiz ? DRIFT * vh / horiz : HORIZ_COST);
    var Yv = [lineTop];
    for (var i = 1; i < n; i += 1) {
      var run = points[i][1] === points[i - 1][1];
      var y = points[i][1];
      if (run) {
        Yv.push(y);
        var back = Yv.length - 2;
        Yv[back] = Math.max(Yv[back - 1] === undefined ? lineTop : Yv[back - 1], Math.min(Yv[back], y - hw * Math.abs(points[i][0] - points[i - 1][0])));
      } else {
        Yv.push(Math.max(Yv[i - 1], y));
      }
    }
    Yv[n - 1] = Math.max(Yv[n - 1], lineBottom);
    var j = 1;
    while (j < n - 1 && Yv[j] < yT) j += 1;
    var yspan = Yv[j] - Yv[j - 1] || 1;
    var t = Math.min(1, Math.max(0, (yT - Yv[j - 1]) / yspan));
    var len = c[j - 1] + (c[j] - c[j - 1]) * t;
    /* first length whose y is at or below the viewport top, under the sticky
       header (HEADER px); no header clamp at p = 0 */
    var top = p > 0 ? sy + HEADER : sy;
    var lo = all;
    for (var a = 0; a < n; a += 1) {
      if (points[a][1] >= top) {
        if (a > 0 && points[a][1] > points[a - 1][1]) {
          lo = c[a - 1] + (c[a] - c[a - 1]) * ((top - points[a - 1][1]) / (points[a][1] - points[a - 1][1]));
        } else lo = c[a];
        break;
      }
    }
    /* last length whose y is at or above the viewport bottom */
    var bottom = sy + vh;
    var hi = 0;
    for (var b = n - 1; b >= 0; b -= 1) {
      if (points[b][1] <= bottom) {
        if (b < n - 1 && points[b + 1][1] > points[b][1]) {
          hi = c[b] + (c[b + 1] - c[b]) * ((bottom - points[b][1]) / (points[b + 1][1] - points[b][1]));
        } else hi = c[b];
        if (b === n - 1) hi = all;
        break;
      }
    }
    if (hi < lo) lo = hi;
    return Math.min(hi, Math.max(lo, len));
  }

  function readTarget() {
    if (!pts.length) return 0;
    var vh = window.innerHeight;
    var sy = window.scrollY;
    var scrollHeight = document.documentElement.scrollHeight;
    return markerLen(vh, sy, scrollHeight, pts);
  }

  function paint() {
    if (!pts.length || !marker) return;
    var p = pointAt(cur);
    marker.style.transform = 'translate3d(' + p[0].toFixed(1) + 'px,' + p[1].toFixed(1) + 'px,0)';
    if (litPath) {
      var f = (cur - litFrom) / Math.max(1, total - litFrom);
      litPath.style.strokeDashoffset = litLen * (1 - Math.min(1, Math.max(0, f)));
    }
    var dark = p[1] < heroBottom;
    bands.forEach(function (b) { if (p[1] >= b.top && p[1] < b.bottom) dark = b.dark; });
    marker.classList.toggle('is-dark', dark);
    stops.forEach(function (s) { s.el.classList.toggle('is-past', cur >= s.len - 2); });
    var end = $('[data-terminal]');
    if (end) end.classList.toggle('is-home', cur >= total - 6);
  }

  function tick() {
    raf = 0;
    if (!pts.length) return;
    var d = target - cur;
    if (reduce) { cur = target; paint(); return; }
    if (Math.abs(d) < .5) { cur = target; paint(); return; }
    var step = d * .12;
    var cap = 170;
    if (step > cap) step = cap;
    if (step < -cap) step = -cap;
    cur += step;
    paint();
    raf = requestAnimationFrame(tick);
  }
  function kick() { if (!raf) raf = requestAnimationFrame(tick); }

  function retarget() {
    if (!pts.length) return;
    if (held) return;
    target = readTarget();
    kick();
  }

  function layoutTrack() {
    measure();
    if (held) { target = heroStops[heroAt] || 0; cur = target; }
    else target = readTarget();
    kick();
    paint();
  }

  if (secs.length) {
    var ns = 'http://www.w3.org/2000/svg';
    lit = document.createElementNS(ns, 'svg');
    lit.setAttribute('class', 'lit');
    lit.setAttribute('aria-hidden', 'true');
    litPath = document.createElementNS(ns, 'path');
    lit.appendChild(litPath);
    document.body.appendChild(lit);
    marker = document.createElement('div');
    marker.className = 'marker';
    marker.setAttribute('aria-hidden', 'true');
    marker.innerHTML = '<b>#4242</b>';
    document.body.appendChild(marker);
    window.addEventListener('scroll', retarget, { passive: true });
    window.addEventListener('resize', layoutTrack);
    window.addEventListener('load', layoutTrack);
    /* #221: brief-form.js sends this event after it shows the brief section. */
    document.addEventListener('ay:sections', layoutTrack);
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(layoutTrack);
    /* #178: content can change height after load (late images, live text).
       Measure the track again when it does, so the lit line stays on the rail. */
    if ('ResizeObserver' in window) {
      var relay = 0;
      new ResizeObserver(function () {
        if (relay) return;
        relay = requestAnimationFrame(function () { relay = 0; layoutTrack(); });
      }).observe(secs[0].parentNode);
    }
  }

  /* Home: the interlock. */
  var panel = $('[data-interlock]');
  if (panel) {
    var conds = $$('.cond', panel);
    var keys = $$('[data-press]', panel);
    var msg = $('[data-msg]', panel);
    var routeEl = $('.route', panel);
    var routeWord = $('[data-route-word]', panel);
    var resetKey = $('[data-reset]', panel);
    var STEPS = [
      { held: 'Missing', state: 'held', pass: 'Passed', done: 'Ticket 42 is linked.', first: 'Link the ticket first.' },
      { held: 'Not found', state: 'warn', pass: 'Passed', done: 'The decision record is in place.', first: 'Add the decision record first.' },
      { held: 'Not recorded', state: 'warn', pass: 'Passed', done: 'Every check passed. The route waits for a named person.', first: 'Record the review first.' },
      { held: 'Waiting', state: 'named-wait', pass: 'Approved', done: 'Approved by Dana Reyes, 14:32 UTC, at commit 3f9c2a1' },
    ];
    var next = 0;
    var cleared = false;
    var busy = false;
    var touched = false;
    var autoTimer = null;
    var refuseTimer = null;

    held = true;

    var word = function (i, w) { $('[data-word]', conds[i]).textContent = w; };
    var state = function (i, s) { conds[i].setAttribute('data-state', s); };
    var setRoute = function (kind, w) { routeEl.setAttribute('data-route', kind); routeWord.textContent = w; };
    var say = function (t, refused, named) {
      msg.textContent = t;
      msg.classList.toggle('is-refused', !!refused);
      msg.classList.toggle('is-named', !!named);
    };
    var moveTo = function (stopIndex) {
      heroAt = stopIndex;
      target = heroStops[stopIndex] || 0;
      kick();
    };

    function baseline() {
      next = 0;
      cleared = false;
      busy = false;
      held = true;
      panel.classList.remove('is-clear');
      STEPS.forEach(function (s, i) {
        word(i, s.held);
        state(i, i === 0 ? 'held' : s.state === 'warn' ? 'warn' : 'wait');
        keys[i].setAttribute('aria-pressed', 'false');
        keys[i].classList.remove('is-refused');
      });
      setRoute('held', 'Merge blocked');
      say('No ticket is linked, so the route stays held.');
      if (resetKey) resetKey.hidden = true;
    }

    function finish(instant) {
      panel.classList.add('is-clear');
      cleared = true;
      setRoute('clear', 'Ready to merge');
      if (resetKey) resetKey.hidden = false;
      var open = function () {
        held = false;
        retarget();
        target = Math.max(target, heroEnd);
        kick();
      };
      /* The junction lands first. Only then does the marker roll. */
      if (instant || reduce) {
        moveTo(heroStops.length - 1);
        open();
      } else {
        setTimeout(function () { moveTo(heroStops.length - 1); }, 400);
        setTimeout(open, 1400);
      }
    }

    function press(i) {
      if (busy) return;
      if (cleared || i < next) {
        var name = $('.cond__name', conds[i]).textContent;
        say(name + ' is already clear.');
        return;
      }
      if (i > next) {
        keys[i].classList.add('is-refused');
        conds[i].classList.add('is-refused');
        say('Refused. ' + (i === 3 ? 'A named person approves last, after every other condition clears.' : STEPS[next].first), true);
        clearTimeout(refuseTimer);
        refuseTimer = setTimeout(function () {
          keys.forEach(function (k) { k.classList.remove('is-refused'); });
          conds.forEach(function (c) { c.classList.remove('is-refused'); });
        }, 1400);
        return;
      }
      busy = true;
      keys[i].setAttribute('aria-pressed', 'true');
      if (i < 3) {
        word(i, 'Running');
        state(i, 'run');
        setRoute('check', 'Checking');
      }
      var settle = function () {
        busy = false;
        word(i, STEPS[i].pass);
        state(i, i === 3 ? 'named' : 'pass');
        say(STEPS[i].done, false, i === 3);
        next = i + 1;
        if (i < 3) {
          setRoute('held', 'Merge blocked');
          moveTo(i + 1);
        } else {
          moveTo(4);
          setTimeout(function () { finish(false); }, reduce ? 0 : 420);
        }
      };
      if (reduce) settle(); else setTimeout(settle, i === 3 ? 160 : 420);
    }

    function stopAuto() {
      clearTimeout(autoTimer);
      autoTimer = null;
      touched = true;
    }

    function autoPlay() {
      if (touched || reduce) return;
      autoTimer = setTimeout(function run() {
        if (touched || cleared) return;
        press(next);
        if (next < 4) autoTimer = setTimeout(run, next === 3 ? 1300 : 1150);
      }, 2600);
    }

    keys.forEach(function (k, i) {
      k.disabled = false;
      k.addEventListener('click', function (e) {
        if (e.isTrusted !== false) stopAuto();
        press(i);
      });
    });
    panel.addEventListener('pointerdown', function () { stopAuto(); });
    panel.addEventListener('keydown', function () { stopAuto(); });
    if (resetKey) {
      resetKey.addEventListener('click', function () {
        stopAuto();
        baseline();
        heroAt = 0;
        layoutTrack();
      });
    }

    /* A visitor who leaves before the route is set still gets the marker. */
    var complete = function () {
      if (cleared) return;
      touched = true;
      clearTimeout(autoTimer);
      STEPS.forEach(function (s, i) {
        word(i, s.pass);
        state(i, i === 3 ? 'named' : 'pass');
        keys[i].setAttribute('aria-pressed', 'true');
      });
      next = 4;
      say(STEPS[3].done, false, true);
      finish(true);
    };
    var started = false;
    if ('IntersectionObserver' in window) {
      new IntersectionObserver(function (entries) {
        entries.forEach(function (en) {
          if (en.isIntersecting) {
            if (!started) { started = true; autoPlay(); }
          } else if (en.boundingClientRect.bottom < 0) {
            complete();
          }
        });
      }, { threshold: [0, .35] }).observe(panel);
    } else {
      autoPlay();
    }

    baseline();
    measure();
    cur = heroStops[0] || 0;
    target = cur;
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(function () {
      measure();
      if (!cleared) { cur = heroStops[heroAt] || 0; target = cur; }
      paint();
    });
    paint();
  }

  /* #276: clamp long testimonial quotes to 4 lines and add an ellipsis button.
     Without this script the full quote shows and no button exists. */
  (function () {
    var list = $('.testimonials__list');
    if (!list) return;
    var cards = $$('.testimonial', list).map(function (fig) {
      var p = $('blockquote p', fig);
      var cap = $('figcaption', fig);
      if (!p || !p.id || !cap) return null;
      var who = cap.textContent.split(',')[0].trim();
      var btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'testimonial__more';
      btn.textContent = '\u2026';
      btn.hidden = true;
      btn.setAttribute('aria-controls', p.id);
      var card = { p: p, btn: btn, open: false };
      var label = function () {
        btn.setAttribute('aria-label', (card.open ? 'Show less of the quote from ' : 'Read the full quote from ') + who);
        btn.setAttribute('aria-expanded', card.open ? 'true' : 'false');
        btn.textContent = card.open ? 'less' : '\u2026';
      };
      label();
      btn.addEventListener('click', function () {
        card.open = !card.open;
        p.classList.toggle('is-clamp', !card.open);
        label();
        list.classList.toggle('has-open', cards.some(function (c) { return c && c.open; }));
        /* The width may have changed while the card was open. */
        if (!card.open) measure();
      });
      p.insertAdjacentElement('afterend', btn);
      p.classList.add('is-clamp');
      return card;
    }).filter(Boolean);
    var measure = function () {
      cards.forEach(function (c) {
        if (c.open) return;
        c.btn.hidden = !(c.p.scrollHeight > c.p.clientHeight + 1);
      });
    };
    measure();
    if (window.ResizeObserver) new ResizeObserver(measure).observe(list);
    else window.addEventListener('resize', measure);
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(measure);
  })();

  /* #208: expose the pure scroll-progress rule for node tests. No-op in the
     browser, where `module` is undefined. */
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { markerLen: markerLen };
  }
})();
