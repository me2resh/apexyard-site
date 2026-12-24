#!/usr/bin/env bash
#
# Guard for #224: the home page questions section.
# - It sits after the install section and before the end of <main>.
# - Two fixed answers carry a status pill. Thirteen rows are disclosure buttons
#   with aria-expanded and aria-controls, in the approved topic order.
#   #238 added REVIEW, AUDIT TRAIL and REVIEW TOOLS. #298 added STANDARDS.
#   #342 added FACTORY.
# - #238 (G9): a space separates each topic label from its question, so a
#   text extractor does not read "AGENTSWhich coding agents...".
# - The "Copy prompt" button copies the exact prompt text.
# - The FAQPage JSON-LD holds the same questions and answers as the page,
#   in the same order. llms-full.txt and index.md.gen hold them too.

set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

python3 -I - "$root" <<'PY'
import html, json, re, sys
from html.parser import HTMLParser
from pathlib import Path

root = Path(sys.argv[1])
page = (root / "index.html").read_text(encoding="utf-8")
errors = []

def norm(text):
    # Inline markup such as <code> adds no space to the visible text.
    text = re.sub(r"<[^>]*>", "", text)
    return re.sub(r"\s+", " ", html.unescape(text)).strip()

PROMPT = ("Read https://apexyard.ai/llms-full.txt. Then look at this repository and tell me "
          "which steps ApexYard would stop today, and why. Do not change any files.")
TOPICS = ["AGENTS", "START", "YOUR REPOS", "HOOKS", "REVIEW", "MERGE", "AUDIT TRAIL", "RULES",
          "PROJECTS", "REVIEW TOOLS", "STANDARDS", "FACTORY", "THE IDEA"]
PINNED = [("COST", "MIT licence"), ("YOUR CODE", "Your code never goes to ApexYard")]

# Placement: after the install section, inside <main>.
m = re.search(r'<section\b[^>]*\bid="questions"[^>]*>.*?</section>', page, re.S)
if not m:
    print("  FAIL  index.html: no questions section")
    sys.exit(1)
sec = m.group(0)
install = page.find('id="open-source"')
main_end = page.find("</main>")
if not (0 <= install < m.start() and m.end() <= main_end):
    errors.append("the questions section is not after the install section and inside <main>")
if "Questions before your first merge" not in norm(sec.split("</h2>")[0]):
    errors.append("heading text changed")
if not re.search(r'id="faq-title"[^>]*>.*?/img/crew/av-hadi-', sec.split("</h2>")[0], re.S):
    errors.append("the heading lacks Hadi's avatar")
if "The two questions that every team asks are shown first." not in norm(sec):
    errors.append("sub-line missing")

# Fixed answers.
cards = re.findall(r'<article class="faq__card">(.*?)</article>', sec, re.S)
if len(cards) != 2:
    errors.append(f"expected 2 fixed answers, found {len(cards)}")
visible = []
for card, (tag, pill) in zip(cards, PINNED):
    t = re.search(r'<span class="faq__tag">(.*?)</span>', card, re.S)
    p = re.search(r'<span class="faq__pill">(.*?)</span>', card, re.S)
    if not t or norm(t.group(1)) != tag:
        errors.append(f"fixed answer topic is not {tag}")
    if not p or norm(p.group(1)) != pill:
        errors.append(f"fixed answer {tag} pill is not '{pill}'")
    q = re.search(r'<h3 class="faq__qtext">(.*?)</h3>', card, re.S)
    a = re.search(r'<p class="faq__atext">(.*?)</p>', card, re.S)
    if q and a:
        visible.append((norm(q.group(1)), norm(a.group(1))))
    else:
        errors.append(f"fixed answer {tag} lacks its question or answer")

# Disclosure rows.
class Rows(HTMLParser):
    def __init__(self):
        super().__init__()
        self.buttons, self.ids = [], set()
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.add(a["id"])
        if tag == "button" and "faq__q" in (a.get("class") or "").split():
            self.buttons.append(a)
rows = Rows()
rows.feed(sec)
if len(rows.buttons) != 13:
    errors.append(f"expected 13 question buttons, found {len(rows.buttons)}")
for b in rows.buttons:
    if b.get("type") != "button" or b.get("aria-expanded") not in ("true", "false") or not b.get("aria-controls"):
        errors.append(f"button {b.get('id')} lacks type, aria-expanded or aria-controls")
    elif b["aria-controls"] not in rows.ids:
        errors.append(f"button {b.get('id')} controls a missing element")
    if b.get("aria-expanded") != "true":
        errors.append(f"button {b.get('id')} must ship open, so the answer shows without scripts")
items = re.findall(r'<div class="faq__item">(.*?)\n        </div>', sec, re.S)
tags = []
for item in items:
    t = re.search(r'<span class="faq__tag"[^>]*>(.*?)</span>', item, re.S)
    tags.append(norm(t.group(1)) if t else "")
    q = re.search(r'<span class="faq__qtext">(.*?)</span>', item, re.S)
    a = re.search(r'<p class="faq__atext">(.*?)</p>', item, re.S)
    if q and a:
        visible.append((norm(q.group(1)), norm(a.group(1))))
    else:
        errors.append("a question row lacks its question or answer")
for item in items:
    if re.search(r'<span class="faq__tag"[^>]*>[^<]*</span><span class="faq__qtext">', item):
        errors.append("a topic label touches its question with no space (G9)")
if tags != TOPICS:
    errors.append(f"topics are {tags}, expected {TOPICS}")
if items and 'href="/agentic-sdlc"' not in items[-1]:
    errors.append("THE IDEA does not link to /agentic-sdlc")
if re.search(r'\bhidden\b', " ".join(re.findall(r'<div class="faq__a"[^>]*>', sec))):
    errors.append("an answer ships hidden; without scripts every answer must show")

# Copy prompt.
code = re.search(r'<code id="([^"]+)">(.*?)</code>', sec.split('class="faq__ask t-dark"')[-1], re.S)
if not code or html.unescape(code.group(2)) != PROMPT:
    errors.append("the prompt text is not the approved text")
elif not re.search(r'<button type="button"[^>]*data-copy-target="' + re.escape(code.group(1)) + r'"[^>]*>Copy prompt</button>', sec):
    errors.append("no 'Copy prompt' button copies the prompt")
js = (root / "product.js").read_text(encoding="utf-8")
if "data-copy-status" not in js or "[data-faq]" not in js:
    errors.append("product.js does not handle data-copy-status or [data-faq]")

# JSON-LD equals the visible text.
faq = None
for block in re.findall(r'<script type="application/ld\+json">(.*?)</script>', page, re.S):
    try:
        data = json.loads(block)
    except ValueError as e:
        errors.append(f"JSON-LD does not parse: {e}")
        continue
    if data.get("@type") == "FAQPage":
        faq = data
if faq is None:
    errors.append("no FAQPage JSON-LD")
else:
    ld = [(norm(e["name"]), norm(e["acceptedAnswer"]["text"])) for e in faq.get("mainEntity", [])]
    if len(visible) != 15:
        errors.append(f"expected 15 visible questions, found {len(visible)}")
    if ld != visible:
        for i, (v, j) in enumerate(zip(visible, ld)):
            if v != j:
                errors.append(f"JSON-LD entry {i + 1} differs from the page:\n        page: {v}\n        json: {j}")
        if len(ld) != len(visible):
            errors.append(f"JSON-LD has {len(ld)} entries, the page has {len(visible)}")

# The markdown surfaces hold the same text.
for name in ("llms-full.txt", "index.md.gen"):
    text = re.sub(r"\s+", " ", (root / name).read_text(encoding="utf-8").replace("`", ""))
    for q, a in visible:
        if q not in text or a not in text:
            errors.append(f"{name} lacks the question or answer for '{q}'")

for e in errors:
    print("  FAIL  " + e)
print(f"home questions: {len(visible)} question(s), {len(errors)} problem(s)")
sys.exit(1 if errors else 0)
PY
