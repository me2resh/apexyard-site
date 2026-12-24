#!/usr/bin/env bash
# Guards for the crew hero, the section intros, the self-hosted fonts and the mark (#144),
# for Hadi, the main thread, on the gate card (#157), and for the hero motion, the row evidence and
# the buyer's question (#160). The card shows one passing example (#342).
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
pass=0; fail=0
ok() { echo "  ok    $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; fail=$((fail + 1)); }
assert() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

pages=("$root"/*.html "$root"/apexdock/index.html "$root"/apexdock/onboarding/index.html)

no_font_host() {
  ! grep -lE 'fonts\.(googleapis|gstatic)\.com' "${pages[@]}" "$root/docs-site/astro.config.mjs" 2>/dev/null | grep .
}
assert "no served page or docs config names a public font host" no_font_host

fonts_exist() {
  local f missing=0
  while read -r f; do
    [ -f "$root$f" ] || { echo "    missing $f"; missing=1; }
  done < <(grep -ohE "/fonts/[A-Za-z0-9_.-]+\.woff2" "$root/site.css" "$root/product.css" "$root/docs-site/src/styles/docs.css" "$root"/apexdock/index.html "$root"/apexdock/onboarding/index.html | sort -u)
  return "$missing"
}
assert "every font file named in a stylesheet exists" fonts_exist

crew_refs_exist() {
  local f missing=0
  while read -r f; do
    [ -f "$root$f" ] || { echo "    missing $f"; missing=1; }
  done < <(grep -ohE "/img/crew/[A-Za-z0-9_.-]+\.(avif|webp|png)" "$root"/index.html "$root"/build.html "$root"/gate.html | sort -u)
  return "$missing"
}
assert "every crew image named in a page exists" crew_refs_exist

# The headline is one h1 with one span per sentence (#176). The tags go, the text stays exact.
hero_tmp=$(mktemp -d)
trap 'rm -rf "$hero_tmp"' EXIT
"$root/.github/scripts/apply-features.sh" "$root" "$hero_tmp/all-on" build,gate,readiness,pricing,cockpit
headline_text() { grep -o '<h1 id="hero-title">.*</h1>' "$hero_tmp/all-on/index.html" | sed -e 's/<[^>]*>//g'; }
assert "home headline" test "$(headline_text)" = 'The gate decides which changes from your agents are merged'
assert "home headline is one sentence line" test "$(grep -o 'class="hero-crew__line"' "$root/index.html" | wc -l | tr -d ' ')" = 1
assert "hero image is preloaded as AVIF" grep -Eq '<link rel="preload" as="image" type="image/avif"[^>]*crew-base-1152\.avif' "$root/index.html"
assert "gate card holds one example of five rows with a merged footer" bash -c "[ \$(grep -c '<li class=\"gc-row' '$root/index.html') -eq 5 ] && grep -Fq 'c873b9c' '$root/index.html'"
no_replay_link() { ! grep -Eq 'gc-replay|data-replay|>Replay<' "$root/index.html" "$root/crew-hero.js" "$root/site.css"; }
assert "the hero card has no Replay link (#216)" no_replay_link
assert "reduced motion turns the story off" grep -Fq '.is-playing *, .is-playing *::before, .is-playing *::after { animation: none !important; }' "$root/site.css"

hero_avif=$(wc -c < "$root/img/crew/crew-base-1152.avif")
assert "hero AVIF at 1440 px is 150 KB or less" test "$hero_avif" -le 153600

intro_count=$(cat "$root/index.html" "$root/build.html" "$root/gate.html" | grep -c 'class="crew-intro"')
assert "five section intros" test "$intro_count" -eq 5
assert "intro images have alt text" bash -c "! grep -hE 'pt-[a-z]+-320\.png\" srcset=[^>]*alt=\"\"' '$root'/index.html '$root'/build.html '$root'/gate.html"

no_old_mark() { ! grep -lE '<text[^>]*>AY</text>' "$root"/*.html; }
assert "no page header draws the old AY square" no_old_mark
assert "headers use the new mark and an HTML wordmark" bash -c "for f in '$root'/index.html '$root'/build.html '$root'/gate.html '$root'/pricing.html; do grep -Fq 'class=\"brand__mark\" src=\"/brand/apexyard-mark.svg\"' \$f && grep -Fq '<span class=\"brand__word\">ApexYard</span>' \$f || exit 1; done"
assert "mark SVGs hold no text" bash -c "! grep -l '<text' '$root'/brand/apexyard-mark*.svg '$root'/favicon.svg"
assert "favicon.svg uses the 16 x 16 small-size viewBox (#304)" grep -Fq 'viewBox="0 0 16 16"' "$root/favicon.svg"

# Hadi, the main thread (#157). Build the old names from parts so this file does not match itself.
old_names=("Sp""ark" "At""las")
no_old_name() {
  local hits
  hits=$(git -C "$root" grep -I -l -F -e "$1" -- . ':(exclude)docs/screenshots' 2>/dev/null)
  [ -z "$hits" ] || { echo "    $1 in: $hits"; return 1; }
}
for n in "${old_names[@]}"; do
  assert "no tracked site file names the old character ${n:0:2}" no_old_name "$n"
done
hadi_images_exist() {
  local f ext missing=0
  for f in av-hadi-48 av-hadi-96 pt-hadi-160 pt-hadi-320; do
    for ext in avif webp png; do
      [ -f "$root/img/crew/$f.$ext" ] || { echo "    missing img/crew/$f.$ext"; missing=1; }
    done
  done
  return "$missing"
}
assert "the twelve Hadi images exist" hadi_images_exist
assert "the hero alt text names Hadi, the main thread" grep -Fq 'Hadi, the main thread, routes the work to the crew' "$root/index.html"

# #206: the install heading carries Hadi's avatar inline; the old role card is gone.
install_section() { sed -n '/id="open-source"/,/<\/section>/p' "$root/index.html"; }
no_main_thread_label() { ! install_section | grep -Eiq 'the main thread'; }
assert "no main-thread role label in the install section" no_main_thread_label
install_heading_has_hadi_avatar() { sed -n '/id="oss-title"/,/<\/h2>/p' "$root/index.html" | grep -Fq '/img/crew/av-hadi-'; }
assert "the install heading carries Hadi's avatar" install_heading_has_hadi_avatar
no_old_role_card_in_install() { ! install_section | grep -Fq 'crew-intro'; }
assert "the old role card is gone from the install section" no_old_role_card_in_install
hadi_slots() { [ "$(grep -c '<span class="gc-hadi[^"]*" aria-hidden="true"></span>' "$root/index.html")" -eq 6 ]; }
assert "Hadi has a decorative slot in each gate row and beside Merged" hadi_slots
assert "the story waits for the card to scroll into view" grep -Fq 'IntersectionObserver' "$root/crew-hero.js"
assert "the human row waits before its tick" grep -Fq '.is-playing .gc-row--approved, .is-playing .hero-crew__floor i:nth-child(5) { --gc-d: var(--gc-human); }' "$root/site.css"

# ---- #160: large Hadi on the crew picture ----
css="$root/site.css"
js="$root/crew-hero.js"
home="$root/index.html"

large_hadi_images() {
  local f ext missing=0
  for f in crew-base-768 crew-base-1152 crew-base-1536 hadi-lg-150 hadi-lg-300; do
    for ext in avif webp png; do
      [ -f "$root/img/crew/$f.$ext" ] || { echo "    missing img/crew/$f.$ext"; missing=1; }
    done
  done
  return "$missing"
}
assert "the picture without Hadi and the large Hadi cut-out exist in three formats" large_hadi_images
no_old_picture() { ! grep -lE '/img/crew/crew-(768|1152|1536)\.' "$root"/*.html; }
assert "no page still names the old crew picture" no_old_picture

sprite_line() { grep 'class="hero-crew__hadi"' "$home"; }
one_sprite() { [ "$(sprite_line | wc -l)" -eq 1 ] && sprite_line | grep -Fq 'aria-hidden="true"' && sprite_line | grep -Fq 'alt=""'; }
assert "one large Hadi sprite, hidden from screen readers, with empty alt text" one_sprite
sprite_is_plain() { ! sprite_line | grep -Eiq 'gc-state|Passed|Approved|<svg'; }
assert "large Hadi never carries text, a tick or a state" sprite_is_plain
for k in 0 1 2 3 4; do
  assert "large Hadi has a stop $k beside a crew member" grep -Eq -- "--lh-s$k: [0-9.]+;" "$css"
done
# #204: large Hadi never walks the crew. He enters last, from the right edge, and parks at home.
no_walk() { ! grep -Eq '^[[:space:]]+gc-lh-[0-5] ' "$css"; }
assert "large Hadi has no walk animation: never from the left, never in the middle of the crew" no_walk
hidden_until_finale() { grep -Eq '^\.has-finale\.is-playing \.hero-crew__hadi \{ opacity: 0; \}' "$css"; }
assert "large Hadi is hidden until the finale" hidden_until_finale
from_right() { sed -n '/@keyframes gc-finale-roll/,/^}/p' "$css" | grep -Eq '0% \{ opacity: 0; transform: translateX\(2[0-9]+%\)'; }
assert "the finale enters from the right edge" from_right
home_is_right() { sed -n '/^\.hero-crew__hadi {/,/^}/p' "$css" | grep -Fq -- '--lh-home: 88.5'; }
assert "large Hadi parks at the bottom right, next to the Founder" home_is_right
one_clock() { [ "$(grep -c -- '--gc-t0: 1s;' "$css")" -eq 1 ]; }
assert "the timeline variables are set in one place" one_clock
stack_block() { sed -n '/^@media (max-width: 899px)/,/^}/p' "$css"; }
stack_home() { stack_block | grep -Fq '.is-playing .hero-crew__hadi'; }
assert "large Hadi stays at home where the picture stacks under the card" stack_home
home_block() { sed -n '/^\.hero-crew__hadi {/,/^}/p' "$css"; }
behind_at_rest() { grep -Fq '@keyframes gc-lh-z' "$css" && home_block | grep -Fq 'z-index: 0'; }
assert "large Hadi sits behind the boot at rest and moves in front only while it walks" behind_at_rest
no_layout_motion() { ! sed -n '/^@keyframes gc-lh-/p' "$css" | grep -Eq '(left|top|margin|width|height):'; }
assert "large Hadi moves by transform only, so it causes no layout shift" no_layout_motion

# ---- #342: one passing example, no pull request block, no switch ----
no_switch() { ! grep -nE 'gc-tab|gc-run|data-run|A passing merge|A blocked merge' "$home" "$css" "$js"; }
assert "the page, the style and the script hold no switch" no_switch
no_blocked_example() {
  ! grep -nE 'gc-swap|gc-bad|gc-ok|gc-fix|gc-state--block|gc-state--na|apexyard#2010|pull/2010|issues/2006|ev-b-' "$home" "$css" "$js"
}
assert "the page, the style and the script hold nothing of the blocked example" no_blocked_example
no_pr_block() { ! grep -nE 'gc-head|gc-title|gc-pr|apexyard#2180|[Pp]ull request #[0-9]' "$home" "$css"; }
assert "the card shows no pull request link, number or title" no_pr_block
card_html() { sed -n '/class="gate-card"/,/<\/section>/p' "$home"; }
foreign_links() { card_html | grep -o 'href="[^"]*"' | grep -v 'href="https://github.com/me2resh/apexyard/' | grep .; }
only_public_links() { ! foreign_links; }
assert "every link in the hero card points at the public ApexYard repository" only_public_links

# ---- #160: row evidence ----
evidence_ok() {
  local h n
  h=$(card_html)
  n=$(echo "$h" | grep -o 'class="gc-more" type="button" aria-expanded="false" aria-controls="ev-' | wc -l)
  [ "$n" -eq 5 ] || { echo "    $n evidence buttons"; return 1; }
  n=$(echo "$h" | grep -o '<div class="gc-ev" id="ev-[a-z]-[0-4]" hidden>' | wc -l)
  [ "$n" -eq 5 ] || { echo "    $n hidden panels"; return 1; }
  n=$(echo "$h" | grep -o '<dt>Evidence</dt><dd><a href="https://github.com/me2resh/apexyard/' | wc -l)
  [ "$n" -eq 5 ] || { echo "    $n evidence links"; return 1; }
  n=$(echo "$h" | grep -o '<dt>Check</dt>' | wc -l)
  [ "$n" -eq 5 ] || { echo "    $n check lines"; return 1; }
  n=$(echo "$h" | grep -o '<dt>Result</dt>' | wc -l)
  [ "$n" -eq 5 ] || { echo "    $n result lines"; return 1; }
  n=$(echo "$h" | grep -c '<dt>By</dt>')
  [ "$n" -eq 5 ]
}
assert "each row has an evidence button and a hidden panel: the check, the result, by whom, a link" evidence_ok
controls_real() {
  local id
  while IFS= read -r id; do
    grep -Fq "id=\"$id\"" "$home" || { echo "    no panel $id"; return 1; }
  done < <(grep -o 'aria-controls="ev-[a-z]-[0-4]"' "$home" | cut -d'"' -f2)
}
assert "every aria-controls value names a real panel" controls_real
assert "the script opens evidence with aria-expanded and closes it on Escape" bash -c "grep -Fq 'aria-expanded' '$js' && grep -Fq \"'Escape'\" '$js' && grep -Fq 'btn.focus()' '$js'"
# #342: without scripts the passing example shows completely. No row and no card is hidden.
shows_without_scripts() {
  ! card_html | grep -E '<(section|ol|li)[^>]* hidden' &&
    ! grep -E 'html:not\(\.js\)[^{]*\.(gate-card|gc-rows|gc-row|gc-foot|gc-merged)' "$css" &&
    grep -Fq 'class="gc-merged"' <<<"$(card_html)"
}
assert "the passing example shows completely without scripts" shows_without_scripts
assert "the row evidence has a visible focus ring" grep -Fq '.gc-more:focus-visible::after { outline: 3px solid var(--focus)' "$css"
assert "evidence links stay above the row's click area" bash -c "sed -n '/^\.gc-fact {/p' '$css' | grep -Fq 'z-index: 2'"

# ---- #160: the buyer's question ----
assert "the MIT line leads the hero" bash -c "sed -n '/<div class=\"hero-crew__copy\">/,/<h1/p' '$home' | grep -Fq 'open-source framework'"
assert "the merge line stays as it was" grep -Fq 'Each merge needs a passing check and the approval of a person your team names.' "$home"
# #342: the merge section keeps a heading stop, and takes its name from it.
assert "the merge line is the h2 of the merge section" grep -Fq '<h2 class="hero-crew__record" id="merge-title"><span class="stn" aria-hidden="true"></span>Each merge needs a passing check and the approval of a person your team names.</h2>' "$home"
assert "the merge section is named by its heading" grep -Fq 'id="merge" data-side="l" role="region" aria-labelledby="merge-title"' "$home"
# No heading in <main> is more than one level below the heading before it.
heading_order() {
  local level last=0
  while IFS= read -r level; do
    [ "$level" -le $((last + 1)) ] || { echo "    h$level after h$last"; return 1; }
    last=$level
  done < <(sed -n '/<main/,/<\/main>/p' "$home" | grep -oE '<h[1-6][ >]' | cut -c3)
  [ "$last" -gt 0 ]
}
assert "the headings of the page skip no level" heading_order
# #342: the approved software factory texts.
lede='Run your AI coding agents as a software factory: every change follows your process, and a person approves each merge.'
question='Is ApexYard a software factory?'
answer='It is the process for one. Agents plan, build, review and test. Your rules check each step, and a person approves each merge. You choose the agents and own the code.'
assert "the line under the headline has the approved text" grep -Fq "<p class=\"hero__sub hero-crew__lede\">$lede</p>" "$home"
question_in_page() { grep -Fq "<span class=\"faq__qtext\">$question</span>" "$home" && grep -Fq "<p class=\"faq__atext\">$answer</p>" "$home"; }
assert "the page shows the approved question and answer" question_in_page
question_in_data() { grep -Fq "\"name\": \"$question\"" "$home" && grep -Fq "\"text\": \"$answer\"" "$home"; }
assert "the structured data holds the approved question and answer" question_in_data
for f in index.md.gen llms-full.txt; do
  for t in "$lede" "### $question" "$answer"; do
    assert "$f holds: ${t:0:40}" grep -Fxq "$t" "$root/$f"
  done
done
hero_html() { sed -n '/id="hero"/,/<\/section>/p' "$home"; }
no_price() { ! hero_html | grep -Eq '(\$|\xC2\xA3|\xE2\x82\xAC)[0-9]'; }
assert "no price in the hero" no_price

outside='Vercel|Linear|Stripe|Notion|Figma|Cursor Cloud|Midjourney'
assert "no outside product names in hero or intros" bash -c "! sed -n '/id=\"hero\"/,/<\\/section>/p' '$root/index.html' | grep -Eiq '$outside'"

# ---- #231: a complete passed example (me2resh/apexyard#2180, ticket #2177 with scenarios) and new-tab links ----
clean_html() { card_html; }
assert "the passed example links pull request 2180 and ticket 2177" bash -c "grep -Fq 'me2resh/apexyard/pull/2180' '$home' &&grep -Fq 'issues/2177\"' '$home'"
# Capture first: `grep -q` exits early, sed then gets SIGPIPE, and pipefail fails the check at random.
plan_names_scenarios() { local c; c=$(clean_html); grep -Fq '>#2177, 9 acceptance criteria, 6 scenarios<' <<<"$c"; }
assert "the passed example's plan step names the criteria and the scenarios" plan_names_scenarios
old_run_gone() { ! grep -Eq 'apexyard#1925|issues/1919|pull/1925|pull/1923|fd1b505|apexyard#1584|issues/1576|pull/1578|c40c4c7|apexyard#934|issues/914|pull/934|pull/930|9a7f7f7|fa4bf37' "$home"; }
assert "the earlier passed examples (#1925, #1584, #934) are gone" old_run_gone
passed_records() {
  local h c
  h=$(clean_html)
  for c in pull/2180#pullrequestreview-6126695214 pull/2180#pullrequestreview-6128492009 pull/2180#pullrequestreview-6125598392 pull/2180#pullrequestreview-6126366828 pull/2180#pullrequestreview-6127682187 pull/2180#pullrequestreview-6125506889 pull/2180#pullrequestreview-6127823817 commit/c873b9cb9975a2f5aaf33a813dd77307e896e4db; do
    echo "$h" | grep -Fq "$c" || { echo "    missing $c"; return 1; }
  done
}
assert "the passed example links the real reviews, the approval and the merge commit" passed_records
links_open_new_tab() {
  local a bad=0 n=0
  while IFS= read -r a; do
    n=$((n + 1))
    echo "$a" | grep -Fq 'target="_blank"' || { echo "    no target: $a"; bad=1; }
    echo "$a" | grep -Eq 'rel="[^"]*noopener' || { echo "    no noopener: $a"; bad=1; }
  done < <(card_html | grep -o '<a [^>]*>')
  [ "$n" -eq 14 ] || { echo "    $n links, expected 14"; bad=1; }
  return "$bad"
}
assert "every link in the gate card opens in a new tab with rel noopener" links_open_new_tab
new_tab_hint() {
  [ "$(card_html | grep -o '</a>' | wc -l)" -eq "$(card_html | grep -o '<span class="vh"> (opens in a new tab)</span></a>' | wc -l)" ]
}
assert "every link in the gate card tells screen readers it opens in a new tab" new_tab_hint

# The finale (#190, #305): Hadi rolls in from the right when the picture's last floor light ends.
assert "the finale starts on the animationend of the picture's last floor light, not a timer" bash -c "grep -q \"addEventListener('animationend'\" '$root/crew-hero.js' && grep -Fq \"'.hero-crew__floor i:nth-child(5)'\" '$root/crew-hero.js' && ! grep -Eq 'setTimeout|setInterval' '$root/crew-hero.js'"
assert "the finale is skipped when the visitor prefers reduced motion" grep -q "prefers-reduced-motion: reduce" "$root/crew-hero.js"
assert "the finale animates only transform and opacity" bash -c "! sed -n '/@keyframes gc-finale-roll/,/^}/p;/@keyframes gc-finale-glow/p' '$root/site.css' | grep -Eq '(left|right|top|bottom|width|height|margin|filter):'"
assert "the finale never loops and leaves no finale-done state" bash -c "! grep -q 'finale-done' '$root/crew-hero.js' && ! grep -Eq 'infinite' <(sed -n '/THE FINALE (#190)/,/The story waits until/p' '$root/site.css')"
card_ends_at_merged() { local c; c=$(card_html | tail -n 3 | tr -d ' \n'); [[ "$c" == *'</a></div></section>' ]]; }
assert "nothing sits below Merged in the gate card (#204)" card_ends_at_merged
no_hint_in_hero() { grep -Fq '<p class="hero__hint" data-feature="pricing">' "$home"; }
assert "the free-checks hint sits behind a paid flag (#204)" no_hint_in_hero
assert "the reduced-motion block shows Hadi at rest" grep -q "has-finale .hero-crew__hadi, .has-finale .hero-crew__floor i.idle { opacity: 1 !important" "$root/site.css"

echo
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
