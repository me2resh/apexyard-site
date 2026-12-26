/* Crew hero: the gate card story (#144, #157, #160, #216, #305).
   The story is CSS only. All times come from the variables in site.css (--gc-*), so the card,
   small Hadi, large Hadi and the floor lights never drift apart.
   Since the home rebuild (#302), the picture and the card are in different sections. Each one is a
   scene that plays its own story: the picture plays when it is on screen, and the card plays when
   it scrolls into view. A scene plays again when it has left the viewport completely and comes
   back. The script opens a row's evidence. It never loops on its own.
   With reduced motion, the card shows the finished state and no story plays. */
(function () {
  var hero = document.getElementById('hero');
  if (!hero) return;
  var card = hero.querySelector('.gate-card');
  if (!card) return;
  var art = hero.querySelector('.hero-crew__art');

  var reduce = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var watch = 'IntersectionObserver' in window;

  // A scene: the element that carries the play classes (scope), and the elements that have a box on
  // screen (targets).
  var scenes = [];
  function scene(scope, targets) {
    var s = { scope: scope, targets: targets, seen: [], due: true };
    for (var n = 0; n < targets.length; n++) s.seen.push(!watch);
    scenes.push(s);
    return s;
  }
  function onScreen(s) {
    for (var n = 0; n < s.seen.length; n++) if (s.seen[n]) return true;
    return false;
  }
  function owner(target) {
    for (var n = 0; n < scenes.length; n++) if (scenes[n].targets.indexOf(target) >= 0) return scenes[n];
    return null;
  }

  // Play a scene from its first frame.
  function play(s) {
    if (!s) return;
    s.due = false;
    s.scope.classList.remove('is-finale');
    s.scope.classList.remove('gc-hold');
    s.scope.classList.remove('is-playing');
    void s.scope.offsetWidth;
    s.scope.classList.add('is-playing');
  }

  // Put a scene back to its first frame and hold it there, out of sight.
  function rewind(s) {
    s.due = true;
    s.scope.classList.remove('is-finale');
    s.scope.classList.remove('is-playing');
    void s.scope.offsetWidth;
    s.scope.classList.add('gc-hold');
    s.scope.classList.add('is-playing');
  }

  var cardScene = null;
  var artScene = null;
  if (!reduce) {
    // The page HTML puts the play class on the whole hero, so the story plays without the script.
    // With the script, each scene carries its own play class.
    hero.classList.remove('is-playing');
    cardScene = scene(card, [card]);
    if (art) {
      artScene = scene(art, [art]);
      // The finale (#190, #204): Hadi enters last, from the right edge only, when the picture's
      // last floor light (the approval) has lit. He parks at the bottom right next to the Founder.
      art.classList.add('has-finale');
      var lastLight = art.querySelector('.hero-crew__floor i:nth-child(5)');
      art.addEventListener('animationend', function (e) {
        if (art.classList.contains('is-finale')) return;
        if (lastLight && e.target === lastLight) art.classList.add('is-finale');
      });
    }
    for (var c = 0; c < scenes.length; c++) {
      scenes[c].scope.classList.add('gc-hold');
      scenes[c].scope.classList.add('is-playing');
    }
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

  if (reduce) return;
  if (!watch) {
    for (var p = 0; p < scenes.length; p++) play(scenes[p]);
    return;
  }
  // Start a scene as soon as any part of it is on screen, a little above the bottom edge.
  // A ratio threshold never fires when the card is taller than the viewport (for example at
  // 400% zoom), which would leave the ticks hidden.
  var start = new IntersectionObserver(function (entries) {
    for (var n = 0; n < entries.length; n++) {
      var s = owner(entries[n].target);
      if (s && s.due && entries[n].isIntersecting) play(s);
    }
  }, { threshold: 0, rootMargin: '0px 0px -15% 0px' });
  // A scene has left the viewport completely: no part of it is on screen.
  // Rewind it, so it plays again from the start when it comes back.
  var leave = new IntersectionObserver(function (entries) {
    for (var n = 0; n < entries.length; n++) {
      var s = owner(entries[n].target);
      if (!s) continue;
      var k = s.targets.indexOf(entries[n].target);
      s.seen[k] = entries[n].isIntersecting || entries[n].intersectionRatio > 0;
    }
    for (var m = 0; m < scenes.length; m++) {
      if (!scenes[m].due && !onScreen(scenes[m])) rewind(scenes[m]);
    }
  }, { threshold: 0 });
  for (var q = 0; q < scenes.length; q++) {
    for (var x = 0; x < scenes[q].targets.length; x++) {
      start.observe(scenes[q].targets[x]);
      leave.observe(scenes[q].targets[x]);
    }
  }
}());
