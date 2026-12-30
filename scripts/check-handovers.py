#!/usr/bin/env python3
"""Every handover between two skills has an eval session, or is on the list with what it waits for.

A handover is a pair: a skill, and another skill that one of its .md files names as beads-superpowers:<name>,
in backticks or in bold. A name inside a longer word or a path does not count, and nor does a name in plain
text. scripts/handovers.txt has one line for each pair, and its top explains the three kinds of line.

Usage: check-handovers.py [ROOT] [--release]     With --release, a pair that still waits for a session fails.
"""
import collections
import pathlib
import re
import sys

# On the same line as the other skill's name, these words tell the agent to go there.
TRIGGER = re.compile(r"\b(?:(?i:uses?|using|invokes?|loads?|runs?)|REQUIRED)\b")


def named(skill, text):
    return re.search(rf"(?<![\w-]){re.escape(skill)}(?![\w-])", text)


def find_pairs(root):
    """Each pair, and whether one of its lines has a trigger."""
    skills = sorted(p.parent.name for p in root.glob("skills/*/SKILL.md"))
    any_name = re.compile("|".join(sorted(map(re.escape, skills), key=len, reverse=True)) or r"(?!)")
    pairs = collections.defaultdict(bool)
    for path in sorted(root.glob("skills/**/*.md")):
        here = path.relative_to(root).parts[1]
        for line in path.read_text(encoding="utf-8").splitlines():
            for other in skills:
                if other != here and re.search(
                        rf"(?<![\w/-])(?:beads-superpowers:|`|\*\*){re.escape(other)}(?![\w/-])", line):
                    # The names go first: "using-superpowers" is not the word "using".
                    pairs[here, other] |= bool(TRIGGER.search(any_name.sub("", line)))
    return pairs


def main():
    args = [a for a in sys.argv[1:] if a != "--release"]
    release = "--release" in sys.argv[1:]
    root = pathlib.Path(args[0]) if args else pathlib.Path(__file__).resolve().parent.parent
    pairs = find_pairs(root)

    # A grader with max: 0 checks that a skill never starts, so it proves no handover.
    graders = collections.defaultdict(str)
    for path in sorted(root.glob("evals/*/*/graders/*.md")):
        text = path.read_text(encoding="utf-8")
        if not re.search(r"^max:\s*0\s*$", text, re.M):
            graders[path.parent.parent.name] += text + "\n"

    seen, count, bad = set(), collections.Counter(), []
    for n, line in enumerate((root / "scripts/handovers.txt").read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split(None, 2)
        kind, colon, text = parts[2].partition(":") if len(parts) == 3 else ("", "", "")
        text = text.strip()
        if not colon or kind not in ("session", "later", "mention"):
            bad.append(f"line {n} is not <from> <to> session:, later: or mention: {line}")
            continue
        pair = (parts[0], parts[1])
        where = f"line {n}, {pair[0]} to {pair[1]}"
        if pair in seen:
            bad.append(f"{where}: the pair is on the list twice")
        elif pair not in pairs:
            bad.append(f"{where}: no such handover in skills/ now. Delete the line, or correct the names")
        elif kind == "session" and not all(named(s, graders[text]) for s in pair):
            bad.append(f'{where}: the graders of the session "{text}" do not name both skills')
        elif kind == "later" and not text:
            bad.append(f"{where}: later: needs the name of the session that it waits for")
        elif kind == "later" and release:
            bad.append(f"{where}: no session yet. It waits for: {text}")
        elif kind == "mention" and not text and pairs[pair]:
            bad.append(f"{where}: the text tells the agent to go there. Give the reason why it is only a mention")
        seen.add(pair)
        count[kind] += 1
    for a, b in sorted(set(pairs) - seen):
        bad.append(f"{a} to {b}: not in scripts/handovers.txt. Add a line, with later: when in doubt")
    if not pairs:
        bad.append("no handover found in skills/: the check looks in the wrong place")
    for b in bad:
        print("HANDOVERS FAIL:", b)
    print(f"handovers: {count['session']} with a session, {count['later']} later, {count['mention']} only a mention")
    return bool(bad)


sys.exit(main())
