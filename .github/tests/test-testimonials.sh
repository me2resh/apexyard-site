#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
python3 "$root/.github/scripts/render-testimonials.py" --check
python3 - "$root" <<'PY'
from pathlib import Path
import json
import subprocess
import sys
import tempfile

root = Path(sys.argv[1])
script = root / '.github/scripts/render-testimonials.py'
original_template = script.read_bytes()
with tempfile.TemporaryDirectory() as directory:
    fixture = Path(directory)
    (fixture / 'data').mkdir()
    page = fixture / 'index.html'
    page.write_text((root / 'index.html').read_text())
    data = fixture / 'data/testimonials.json'
    # Start from the first entry, so the cases below hold for any data size.
    entries = json.loads((root / 'data/testimonials.json').read_text())[:1]
    def write():
        data.write_text(json.dumps(entries))
    def run(check=False, success=True):
        result = subprocess.run([sys.executable, str(script), '--root', str(fixture)] + (['--check'] if check else []), capture_output=True, text=True)
        assert (result.returncode == 0) == success, result.stdout + result.stderr
        return result.stdout + result.stderr
    write()
    page.write_text(page.read_text().replace('Mostafa, Founding Engineer', 'Drift'))
    assert 'entry 1 (Mostafa)' in run(check=True, success=False)
    run()
    entries.append(dict(entries[0], name='Second', company='Hidden Company'))
    write(); run(); run(check=True)
    html = page.read_text()
    assert '<ul class="testimonials__list">' in html and html.count('<figure class="testimonial">') == 2
    assert 'Hidden Company' not in html
    assert 'id="testimonial-quote-1"' in html and 'id="testimonial-quote-2"' in html
    assert '<button' not in html.split('BEGIN testimonials')[1].split('END testimonials')[0]  # no button without JS: site.js adds it
    assert script.read_bytes() == original_template
    entries[1]['credit'] = 'name'
    write(); run()
    assert '<figcaption>Second</figcaption>' in page.read_text()
    entries[1]['credit'] = 'name+title+company'
    write(); run()
    assert 'Second, Founding Engineer, Hidden Company' in page.read_text()
    del entries[1]['company']
    write(); assert 'company required' in run(success=False)
    entries[1]['credit'] = 'invalid'
    write(); assert 'invalid credit' in run(success=False)
    entries.pop()
    entries[0]['quote'] = '<script>"&\'</script>'
    entries[0]['name'] = '<Name>'
    entries[0]['title'] = 'Engineer & "Founder"'
    write(); run()
    html = page.read_text()
    assert '&lt;script&gt;&quot;&amp;&#x27;&lt;/script&gt;' in html
    assert '&lt;Name&gt;, Engineer &amp; &quot;Founder&quot;' in html
    entries.clear()
    write(); run(); run(check=True)
    assert 'id="testimonials"' not in page.read_text() and 'What teams say' not in page.read_text()
    # Packaging publishes the committed page as it is and never the data file.
    page.write_text((root / 'index.html').read_text())
    subprocess.run(['bash', str(root / '.github/scripts/public-tree.sh'), str(fixture), str(fixture / 'published')], check=True)
    assert not (fixture / 'published/data').exists()
    assert (fixture / 'published/index.html').read_text() == page.read_text()
site = (root / 'site.js').read_text()
for needle in ("'aria-controls'", "'aria-expanded'", 'Read the full quote from ', 'Show less of the quote from ', 'scrollHeight > c.p.clientHeight + 1', 'document.fonts.ready'):
    assert needle in site, needle
# A card collapsed after a resize must be measured again (#276 review): its button hides when the quote now fits.
handler = site.split("btn.addEventListener('click', function () {")[1].split('});')[0]
assert 'if (!card.open) measure();' in handler, 'collapse re-measures the quote'
css = (root / 'site.css').read_text()
assert '.js .testimonials__list .testimonial blockquote p.is-clamp { max-height: calc(4 * 1.55em); overflow: hidden; }' in css
assert '.js .testimonials__list .testimonial blockquote { position: relative; max-width: 68ch; }' in css, 'the dots sit at the text edge, not the card edge'
assert 'line-clamp' not in css.split('#276')[1].split('An open card grows alone')[0], 'one ellipsis only: no browser line-clamp ellipsis'
assert '.testimonial__more:focus-visible' in css
print('testimonials: drift, shared list template, credit, validation, escaping, empty data and packaging pass')
PY
