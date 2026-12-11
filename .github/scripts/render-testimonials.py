#!/usr/bin/env python3
"""Render the home testimonials from data/testimonials.json, or check for drift."""
import argparse
from datetime import date
from html import escape
import json
from pathlib import Path
import re


def render(entries):
    if not isinstance(entries, list):
        raise ValueError('testimonials: expected a JSON array')
    figures = []
    for number, entry in enumerate(entries, 1):
        label = f'testimonials entry {number}'
        if not isinstance(entry, dict):
            raise ValueError(f'{label}: expected an object')
        label += f' ({entry.get("name", "unnamed")})'
        required = {'quote', 'name', 'title', 'credit', 'consent_date'}
        if required - entry.keys() or entry.keys() - (required | {'company'}):
            raise ValueError(f'{label}: unexpected or missing fields')
        if any(not isinstance(value, str) or not value.strip() for value in entry.values()):
            raise ValueError(f'{label}: fields must be nonempty strings')
        if entry['credit'] not in ('name', 'name+title', 'name+title+company'):
            raise ValueError(f'{label}: invalid credit')
        if entry['credit'] == 'name+title+company' and 'company' not in entry:
            raise ValueError(f'{label}: company required')
        if not re.fullmatch(r'\d{4}-\d{2}-\d{2}', entry['consent_date']):
            raise ValueError(f'{label}: invalid consent_date')
        try:
            date.fromisoformat(entry['consent_date'])
        except ValueError as error:
            raise ValueError(f'{label}: invalid consent_date') from error
        fields = {key: escape(value, quote=True) for key, value in entry.items()}
        credit = ', '.join(fields[key] for key in entry['credit'].split('+'))
        figures.append(f'<figure class="testimonial"><blockquote><p id="testimonial-quote-{number}">{fields["quote"]}</p></blockquote><figcaption>{credit}</figcaption></figure>')
    if not figures:
        return ''
    body = figures[0] if len(figures) == 1 else '<ul class="testimonials__list">\n' + '\n'.join(f'<li>{figure}</li>' for figure in figures) + '\n</ul>'
    return '''  <section class="section sec t-deep testimonials" id="testimonials" aria-labelledby="testimonials-title" data-side="l">
<div class="join join--rl" aria-hidden="true"><i></i><i></i><i></i></div><div class="rail" aria-hidden="true"></div>
    <div class="wrap">
      <h2 class="section__title" id="testimonials-title"><span class="stn" aria-hidden="true"></span>What teams say</h2>
      ''' + body + '''
    </div>
  </section>'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument('--data', type=Path, help='Override the data source for deploy trees')
    args = parser.parse_args()
    entries = json.loads((args.data or args.root / 'data/testimonials.json').read_text())
    content = render(entries)
    page = args.root / 'index.html'
    text = page.read_text()
    pattern = r'<!-- BEGIN testimonials -->.*?<!-- END testimonials -->'
    if len(re.findall(pattern, text, re.S)) != 1:
        raise ValueError('index.html: expected one marked testimonials block')
    block = '<!-- BEGIN testimonials -->\n' + (content + '\n' if content else '') + '<!-- END testimonials -->'
    updated = re.sub(pattern, lambda _: block, text, flags=re.S)
    if args.check and updated != text:
        names = ', '.join(f'entry {i} ({entry["name"]})' for i, entry in enumerate(entries, 1)) or 'empty data'
        raise ValueError(f'index.html: testimonials differ from data: {names}')
    if not args.check and updated != text:
        page.write_text(updated)
    print('testimonials: match' if args.check else 'testimonials: rendered')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError) as error:
        raise SystemExit(str(error))
