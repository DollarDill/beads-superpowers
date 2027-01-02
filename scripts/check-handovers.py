#!/usr/bin/env python3
"""Every handover between two skills has an eval session, or is on the list with what it waits for.

A handover is a pair: a skill, and another skill that one of its .md files names. A name with a hyphen counts
wherever it stands. A name without one counts only as beads-superpowers:<name>, in backticks or in bold. A name
inside a longer word or a path does not count. scripts/handovers.txt has one line for each pair, and its top
explains the three kinds of line.

Each skill that an agent can start is in a session too. One that no handover puts there has a line with the
word "alone" in place of the second skill. A skill with disable-model-invocation is for the user to start.

Usage: check-handovers.py [ROOT] [--release]     With --release, a pair that still waits for a session fails.
"""
import collections
import pathlib
import re
import sys

def named(skill, text):
    return re.search(rf"(?<![\w-]){re.escape(skill)}(?![\w-])", text)


def find_pairs(root):
    skills = sorted(p.parent.name for p in root.glob("skills/*/SKILL.md"))
    pairs = set()
    for path in sorted(root.glob("skills/**/*.md")):
        here = path.relative_to(root).parts[1]
        text = path.read_text(encoding="utf-8")
        for other in skills:
            mark = "" if "-" in other else r"(?:beads-superpowers:|`|\*\*)"
            if other != here and re.search(rf"(?<![\w/-]){mark}{re.escape(other)}(?![\w/-])", text):
                pairs.add((here, other))
    return pairs


def main():
    args = [a for a in sys.argv[1:] if a != "--release"]
    if any(a.startswith("--") for a in args):
        sys.exit("usage: check-handovers.py [ROOT] [--release]")
    release = "--release" in sys.argv[1:]
    root = pathlib.Path(args[0]) if args else pathlib.Path(__file__).resolve().parent.parent
    pairs = find_pairs(root)

    # A grader with max: 0 checks that a skill never starts, so it proves no handover.
    graders = collections.defaultdict(str)
    for path in sorted(root.glob("evals/*/*/graders/*.md")):
        prompt = path.parent.parent / "prompt.md"
        if not (prompt.is_file() and re.search(r"^tags:\s*\[(?:[^\]]*,)?\s*session\s*[,\]]",
                                               prompt.read_text(encoding="utf-8"), re.M)):
            continue
        text = path.read_text(encoding="utf-8")
        if not re.search(r"^max:\s*0\s*$", text, re.M):
            graders[path.parent.parent.name] += text + "\n"

    skills = {p.parent.name: p.read_text(encoding="utf-8") for p in root.glob("skills/*/SKILL.md")}
    seen, played, count, bad = set(), set(), collections.Counter(), []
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
        alone = parts[1] == "alone"
        where = f"line {n}, {pair[0]} to {pair[1]}"
        if pair in seen:
            bad.append(f"{where}: the pair is on the list twice")
        elif alone and parts[0] not in skills:
            bad.append(f"{where}: no such skill. Delete the line, or correct the name")
        elif alone and kind == "mention":
            bad.append(f"{where}: a skill alone needs session: or later:")
        elif not alone and pair not in pairs:
            bad.append(f"{where}: no such handover in skills/ now. Delete the line, or correct the names")
        elif kind == "session" and not all(named(s, graders[text]) for s in (pair[:1] if alone else pair)):
            bad.append(f'{where}: no eval "{text}" with the tag session has graders that name the skills of this line')
        elif kind == "later" and not text:
            bad.append(f"{where}: later: needs the name of the session that it waits for")
        elif kind == "later" and release:
            bad.append(f"{where}: no session yet. It waits for: {text}")
        elif kind == "mention" and not text:
            bad.append(f"{where}: mention: needs the reason why it is no handover")
        seen.add(pair)
        if kind != "mention":
            played.update(pair)
        count[kind] += 1
    for a, b in sorted(pairs - seen):
        bad.append(f"{a} to {b}: not in scripts/handovers.txt. Add a line, with later: when in doubt")
    for name in sorted(skills.keys() - played):
        if not re.search(r"^disable-model-invocation:\s*true\s*$", skills[name].split("\n---", 1)[0], re.M):
            bad.append(f"{name}: no session has this skill. Add the line: {name} alone later:<session>")
    if not pairs:
        bad.append("no handover found in skills/: the check looks in the wrong place")
    for b in bad:
        print("HANDOVERS FAIL:", b)
    print(f"handovers: {count['session']} with a session, {count['later']} later, {count['mention']} only a mention")
    return bool(bad)


sys.exit(main())
