#!/usr/bin/env bash
# The parts of a picture have letters only when the text of its page uses them, and
# then every letter that the text names is in the picture. Optional arguments: pages.
# A page of an old release keeps the picture that it shipped with.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [ $# -eq 0 ]; then
  set --
  while IFS= read -r f; do set -- "$@" "$f"; done < <(git ls-files README.md INSTALL.md 'docs/*.md' ':!docs/releases/*')
fi
python3 -I - "$@" <<'PY'
import html, os, re, sys
CELL = re.compile(r"<mxCell [^>]*>")
def letters(xml):
    for cell in CELL.findall(xml):
        if "fillColor=#7C3AED" in cell:
            value = re.search(r'\bvalue="([A-Z]\d?[a-z]?)"', cell)
            if value:
                yield value.group(1)
bad = pictures = lettered = 0
for page in sys.argv[1:]:
    text = open(page, encoding="utf-8").read()
    links = re.findall(r"!\[[^\]]*\]\(([^)]+\.svg)\)", text)
    prose = re.sub(r"!\[[^\]]*\]\([^)]*\)|```.*?```|`[^`]*`|\]\([^)]*\)", " ", text, flags=re.S)
    prose = re.sub(r"\A---.*?---\n", "", prose, flags=re.S)
    # "D2 is", "(B)", "(F, G)", "| A. Developer", "## B. Plan", "table C"
    named = set(re.findall(r"\b([A-Z]\d[a-z]?)\b", prose)) - {"C4", "K8", "S3", "P0", "P1", "P2", "P3"}    # P0 to P3 are priorities
    named |= set(re.findall(r"^(?:\||#+) *([A-Z])\. ", prose, flags=re.M)) | set(re.findall(r"\btable ([A-Z])\b", prose))
    for group in re.findall(r"\(([A-Z](?:, [A-Z])*)\)", prose):
        named |= set(group.split(", "))
    drawn = set()
    for link in links:
        path = os.path.join(os.path.dirname(page), link)
        if link.startswith("http") or not os.path.exists(path):
            continue
        pictures += 1
        svg = open(path, encoding="utf-8").read()
        content = re.search(r'content="([^"]*)"', svg)
        found = set(letters(html.unescape(content.group(1)))) if content else set()
        lettered += bool(found)
        drawn |= found
    drawn |= {d[:2] for d in drawn if len(d) == 3}    # D3 is the whole of D3a, D3b and so on
    if drawn and not named:
        bad += 1; print(f"{page}: the picture has letters {sorted(drawn)}, and the text names none")
    if links and named - drawn:
        bad += 1; print(f"{page}: the text names {sorted(named - drawn)}, and no picture on the page has it")
if not pictures:
    sys.exit("no pictures found")
print(f"{pictures} pictures, {lettered} with letters, {bad} faults")
sys.exit(bad > 0)
PY
