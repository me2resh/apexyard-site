"""#242: fail when any CSS rule could recolour the OpenAI Blossom image.

Strips comments, reads every rule (also inside @media), and fails when a rule
whose selector reaches the logo class or any img applies mask, filter, fill or
a blend mode. It also fails when the CSS names the Blossom files.
"""
import re
import sys

css = open(sys.argv[1], encoding="utf-8").read()
css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
banned = re.compile(r"(?<![\w-])(-webkit-)?(mask|mask-image|filter|fill|mix-blend-mode)\s*:")
bad = []
for sel, body in re.findall(r"([^{}]+)\{([^{}]*)\}", css):
    if re.search(r"harness__logo|\bimg\b|openai", sel) and banned.search(body):
        bad.append(" ".join(sel.split()))
if "openai-blossom" in css:
    bad.append("CSS names the Blossom files")
for item in bad:
    print("    " + item)
sys.exit(1 if bad else 0)
