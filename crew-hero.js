/* Crew hero: the gate card story (#144, #157, #160, #216).
   The story is CSS only. All times come from the variables in site.css (--gc-*), so the card,
   small Hadi, large Hadi and the floor lights never drift apart.
   This file starts the story when the card scrolls into view. It plays the story again when the
   card has left the viewport completely and comes back, and when a tab is clicked. It switches
   between the two examples and opens a row's evidence. It never loops on its own.
   With reduced motion, the card shows the finished state and the story never plays. */
(function () {
  var hero = document.getElementById('hero');
  if (!hero) return;
  var card = hero.querySelector('.gate-card');
  if (!card) return;
  var runs = card.querySelectorAll('.gc-run');
  var tabs = card.querySelectorAll('.gc-tab');

  // The finale (#190, #204): Hadi enters last, from the right edge only, when the story's last
  // element ends. He parks at the bottom right next to the Founder. Each replay runs it again.
  var reduce = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (!reduce) {
    hero.classList.add('has-finale');
    hero.addEventListener('animationend', function (e) {
      if (hero.classList.contains('is-finale')) return;
      if (e.target.classList && e.target.classList.contains('gc-merged')) hero.classList.add('is-finale');
    });
  }

  // due is true while the story waits to play from its first frame.
  var due = true;
  function play() {
    if (reduce) return;
    due = false;
    hero.classList.remove('is-finale');
    hero.classList.remove('gc-hold');
    hero.classList.remove('is-playing');
    void hero.offsetWidth;
    hero.classList.add('is-playing');
  }

  // Put the story back to its first frame and hold it there, out of sight.
  function rewind() {
    hero.classList.remove('is-finale');
    hero.classList.remove('is-playing');
    void hero.offsetWidth;
    hero.classList.add('gc-hold');
    hero.classList.add('is-playing');
  }

  // Row evidence. One row is open at a time. Escape closes it and puts focus back on its button.
  function closeEvidence() {
    var open = card.querySelectorAll('.gc-row.is-open');
    for (var n = 0; n < open.length; n++) {
      var btn = open[n].querySelector('.gc-more');
      var panel = document.getElementById(btn.getAttribute('aria-controls'));
      open[n].classList.remove('is-open');
      btn.setAttribute('aria-expanded', 'false');
      if (panel) panel.hidden = true;
    }
  }
  card.addEventListener('click', function (e) {
    var btn = e.target.closest ? e.target.closest('.gc-more') : null;
    if (!btn) return;
    var panel = document.getElementById(btn.getAttribute('aria-controls'));
    var row = btn.closest('.gc-row');
    var wasOpen = btn.getAttribute('aria-expanded') === 'true';
    closeEvidence();
    if (!wasOpen && panel && row) {
      row.classList.add('is-open');
      btn.setAttribute('aria-expanded', 'true');
      panel.hidden = false;
    }
  });
  card.addEventListener('keydown', function (e) {
    if (e.key !== 'Escape' && e.key !== 'Esc') return;
    var row = card.querySelector('.gc-row.is-open');
    if (!row) return;
    var btn = row.querySelector('.gc-more');
    closeEvidence();
    btn.focus();
  });

  // The two examples: a merge that passed and a merge that was blocked.
  function show(name) {
    closeEvidence();
    for (var n = 0; n < runs.length; n++) {
      runs[n].classList.toggle('is-active', runs[n].getAttribute('data-run') === name);
    }
    for (var m = 0; m < tabs.length; m++) {
      tabs[m].setAttribute('aria-pressed', tabs[m].getAttribute('data-run') === name ? 'true' : 'false');
    }
    hero.setAttribute('data-run', name);
    play();
  }
  for (var t = 0; t < tabs.length; t++) {
    tabs[t].addEventListener('click', function (e) {
      var name = e.currentTarget.getAttribute('data-run');
      if (hero.getAttribute('data-run') !== name) show(name);
      else play();
    });
  }

  if (!reduce && 'IntersectionObserver' in window) {
    hero.classList.add('gc-hold');
    // Start as soon as any part of the card is on screen, a little above the
    // bottom edge. A ratio threshold never fires when the card is taller than
    // the viewport (for example at 400% zoom), which would leave the ticks hidden.
    var start = new IntersectionObserver(function (entries) {
      for (var n = 0; n < entries.length; n++) {
        if (entries[n].isIntersecting && due) {
          play();
          return;
        }
      }
    }, { threshold: 0, rootMargin: '0px 0px -15% 0px' });
    // The card has left the viewport completely: no part of it is on screen.
    // Rewind the story, so it plays again from the start when the card comes back.
    // Below 900 px the picture sits above the card and is part of the story (the floor
    // lights and Hadi), so the story rewinds only when the picture is off screen too.
    // Else a visitor at the top of the page would see the picture reset.
    var art = hero.querySelector('.hero-crew__art');
    var parts = art ? [card, art] : [card];
    var seen = [true, true];
    var leave = new IntersectionObserver(function (entries) {
      for (var n = 0; n < entries.length; n++) {
        var k = parts.indexOf(entries[n].target);
        if (k >= 0) seen[k] = entries[n].isIntersecting || entries[n].intersectionRatio > 0;
      }
      var gone = true;
      for (var m = 0; m < parts.length; m++) if (seen[m]) gone = false;
      if (gone && !due) {
        due = true;
        rewind();
      }
    }, { threshold: 0 });
    start.observe(card);
    for (var q = 0; q < parts.length; q++) leave.observe(parts[q]);
  }
}());
