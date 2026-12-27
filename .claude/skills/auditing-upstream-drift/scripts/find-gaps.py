#!/usr/bin/env python3
"""List each upstream sentence that has no counterpart in our skills.

Usage: python3 -I find-gaps.py <upstream skills folder> <our skills folder> [skill ...]

We reword everything, so a text diff shows nothing useful. This scores each
upstream sentence by the rare words that it shares with our closest sentence,
and prints the ones below 0.52. A low score is a lead, not a finding: read our
text before you say that something is missing.
"""
import collections, math, pathlib, re, sys

LIMIT = 0.52
STOP = set("the a an and or of to in is it that this for with on as are be you your not do does if when by at from its "
           "their they then than into one each so can will has have but no only what which who how every any all before "
           "after never always must use using run say them out up there here also just more most other own same".split())


def words(text):
    return {w[:7] for w in re.findall(r"[a-z][a-z0-9_-]{2,}", text.lower()) if w not in STOP}


def sentences(path):
    text = path.read_text(encoding="utf-8", errors="ignore")
    text = re.sub(r"\A---.*?---\n", "", text, count=1, flags=re.S)
    text = re.sub(r"```.*?```", " ", text, flags=re.S)
    for block in re.split(r"\n\s*\n|\n(?=\s*[-*|\d#])", text):
        block = re.sub(r"\s+", " ", block).strip()
        parts = [block] if block.startswith("|") else re.split(r"(?<=[.!?:])\s+(?=[A-Z*`\"])", block)
        yield from (p for p in parts if len(words(p)) >= 5)


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    up, ours = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    mine = [words(s) for p in ours.rglob("*.md") for s in sentences(p)]
    if not mine:
        sys.exit(f"no skill text found in {ours}")
    seen_in = collections.Counter(w for m in mine for w in m)
    index = collections.defaultdict(list)
    for i, m in enumerate(mine):
        for w in m:
            index[w].append(i)

    def weight(w):
        return math.log((len(mine) + 1) / (seen_in.get(w, 0) + 1))

    names = sys.argv[3:] or sorted(p.name for p in up.iterdir() if p.is_dir())
    total = gaps = 0
    for name in names:
        if not (up / name).is_dir():
            sys.exit(f"no upstream skill named {name}")
        if not (ours / name).is_dir():
            print(f"## {name}: we do not ship this skill")
            continue
        for path in sorted((up / name).rglob("*.md")):
            rows = []
            for s in sentences(path):
                total += 1
                have, score = words(s), collections.Counter()
                for w in have:
                    for i in index.get(w, ()):
                        score[i] += weight(w)
                best = max(score.values(), default=0) / (sum(map(weight, have)) or 1)
                if best < LIMIT:
                    rows.append(f"  {best:.2f} {s[:300]}")
            if rows:
                gaps += len(rows)
                print(f"## {path.relative_to(up)}", *rows, sep="\n")
    print(f"{total} upstream sentences read, {gaps} with no close match")


main()
