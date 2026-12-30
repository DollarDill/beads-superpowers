#!/usr/bin/env python3
"""Every question with choices in a skill has an eval that checks that no choice is dropped.

An agent that wants a short reply can cut a question to a yes or no, and the user never learns what
was left out. So each JSON question block in skills/ needs a grader, evals/<skill>/<case>/graders/every-choice.md,
that names the question by its header and each choice by its label, all in double quotes. A question that is
the same in several skills needs one. A changed label fails here until its eval is changed too.

Usage: check-question-evals.py [ROOT]
"""
import json
import pathlib
import re
import sys

# Two plain ways on, where a dropped one loses no step of the work.
EXEMPT = {"Visual", "Output mode"}


def main():
    root = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent
    graders = [p.read_text(encoding="utf-8") for p in sorted(root.glob("evals/*/*/graders/every-choice.md"))]
    seen, bad = 0, []
    for path in sorted(root.glob("skills/**/*.md")):
        for block in re.findall(r"^```json\n(.*?)^```", path.read_text(encoding="utf-8"), re.S | re.M):
            if '"questions"' not in block:
                continue
            try:
                questions = json.loads(block)["questions"]
            except (ValueError, KeyError, TypeError) as e:
                bad.append(f"{path.relative_to(root)}: a question block does not parse: {e}")
                continue
            for q in questions:
                seen += 1
                if q["header"] in EXEMPT:
                    continue
                want = [q["header"]] + [o["label"].removesuffix(" (Recommended)") for o in q["options"]]
                if not any(all(f'"{w}"' in g for w in want) for g in graders):
                    bad.append(f'{path.relative_to(root)}: the question "{q["header"]}" has no every-choice.md '
                               f'that names it and each of: {", ".join(want[1:])}')
    if not seen:
        bad.append("no question found in skills/: the check looks in the wrong place")
    for b in bad:
        print("QUESTION-EVALS FAIL:", b)
    if not bad:
        print(f"question evals: {seen} questions, each with an eval or a reason")
    return bool(bad)


sys.exit(main())
