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
    "us-session-stress-test-picked": [
        ("skills/writing-plans/SKILL.md",
         '      {"label": "Approved + stress-test (Recommended)", "description": "Plan looks good. Run an adversarial stress-test before execution"},\n'),
        ("skills/writing-plans/SKILL.md",
         "- **Approved + stress-test** → invoke the `stress-test` skill with the plan path (`.internal/plans/YYYY-MM-DD-<feature-name>.md`) as the Mode-A artifact; when it completes, proceed to **Execution Handoff**.\n"),
        ("skills/brainstorming/references/after-the-design.md",
         '      {"label": "Approved + stress-test (Recommended)", "description": "Spec looks good. Run an adversarial stress-test before writing the plan"},\n'),
        ("skills/brainstorming/references/after-the-design.md",
         "- **Approved + stress-test** → invoke the `stress-test` skill with the spec path (`.internal/specs/YYYY-MM-DD-<topic>-design.md`) as the Mode-A artifact; when it completes, invoke `writing-plans`.\n"),
    ],
    "us-session-bug-midway": [
        ("skills/systematic-debugging/SKILL.md",
         "   - Before claiming the fix works, run the `beads-superpowers:verification-before-completion` skill: evidence before claims.\n"),
        ("skills/systematic-debugging/SKILL.md",
         "- **verification-before-completion**: verify the fix before claiming success.\n"),
        ("skills/using-superpowers/SKILL.md",
         '- "Fix this bug" → beads-superpowers:systematic-debugging first, then domain skills.\n'),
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
