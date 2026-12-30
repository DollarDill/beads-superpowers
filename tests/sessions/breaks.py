#!/usr/bin/env python3
"""Cut one named piece of skill text, to prove that a session notices.

breaks.py <root> <session>   edits <root> in place
breaks.py --list             prints the sessions that have a break

A text that is not found exactly once stops it, and then no file changes.
"""
import pathlib
import sys

# session: pairs of (file, exact text to delete). A pair (start, end) in place of
# the text deletes from the start marker up to the end marker, which stays.
BREAKS = {
    "us-session-idea-to-build-choice": [
        ("skills/writing-plans/SKILL.md", ("\n## Execution Handoff\n", "\n## Integration\n")),
    ],
    "us-session-finish": [
        ("skills/finishing-a-development-branch/SKILL.md",
         ("\n### Step 3.5: Docs-Audit Gate\n", "\n### Step 4: Present Options\n")),
        ("skills/finishing-a-development-branch/SKILL.md",
         "- **document-release**: invoked by Step 3.5 (Docs-Audit Gate) before merge/PR options.\n"),
    ],
}


def cut(text, what, name):
    for marker in (what,) if isinstance(what, str) else what:
        if text.count(marker) != 1:
            sys.exit(f"breaks: {name}: found {text.count(marker)} times, not once: {marker.strip()!r}")
    if isinstance(what, str):
        return text.replace(what, "")
    start, end = text.index(what[0]), text.index(what[1])
    if start > end:
        sys.exit(f"breaks: {name}: the end comes before the start: {what[0].strip()!r}")
    return text[:start] + text[end:]


def main():
    if sys.argv[1:] == ["--list"]:
        print("\n".join(BREAKS))
        return
    if len(sys.argv) != 3:
        sys.exit("usage: breaks.py <root> <session> | --list")
    root, session = pathlib.Path(sys.argv[1]), sys.argv[2]
    if session not in BREAKS:
        sys.exit(f"breaks: no break for {session}")
    new = {}
    for name, what in BREAKS[session]:
        text = new[name] if name in new else (root / name).read_text(encoding="utf-8")
        new[name] = cut(text, what, name)
    for name, text in new.items():
        (root / name).write_text(text, encoding="utf-8")


main()
