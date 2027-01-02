#!/usr/bin/env python3
"""Cut one named piece of skill text, to prove that a session notices.

breaks.py <root> <session>   edits <root> in place
breaks.py --list             prints the sessions that have a break

A text that is not found exactly once stops it, and then no file changes.
"""
import pathlib
import sys

# session: (file, exact text to delete), or (file, exact text, the text that takes its place).
# A pair (start, end) as the text deletes from the start marker up to the end marker, which stays.
# Every other line that could start the same handover goes too, or the session passes on that line.
PLANS = "skills/writing-plans/SKILL.md"
DESIGN = "skills/brainstorming/references/after-the-design.md"
FINISH = "skills/finishing-a-development-branch/SKILL.md"
BREAKS = {
    # Must then fail: build-method-choices.
    "us-session-idea-to-build-choice": [
        (PLANS, ("\n## Execution Handoff\n", "\n## Integration\n")),
        (PLANS, "REQUIRED SUB-SKILL: Use beads-superpowers:subagent-driven-development or beads-superpowers:executing-plans (the method is chosen at the Execution Handoff) to implement this plan task-by-task. ",
         "Implement this plan task-by-task. "),
        (PLANS, " and proceed to choose execution method"),
        (PLANS, "; when it completes, ask the **Execution Handoff** question now: who builds is your partner's choice"),
        (PLANS, "proceed to **Execution Handoff** directly.", "the plan is ready."),
        (PLANS, "**Invokes:**\n- **subagent-driven-development**: execution handoff (user choice).\n- **executing-plans**: execution handoff (user choice).\n\n"),
        ("skills/executing-plans/SKILL.md", " (your human partner chose inline execution at the writing-plans handoff, or no subagent tool is available)"),
    ],
    # Must then fail: result-in-the-plan.
    "us-session-stress-test-picked": [
        (PLANS, '      {"label": "Approved + stress-test (Recommended)", "description": "Plan looks good. Run an adversarial stress-test before execution"},\n'),
        (PLANS, " Skip stress-test and proceed to choose", " Proceed to choose"),
        (PLANS, ("- **Approved + stress-test** ", "- **Approved** ")),
        (PLANS, "<!-- Canonical 3-option stress-test gate: keep identical to brainstorming/references/after-the-design.md -->\n\n"),
        (PLANS, '\n**Pairs with:** **stress-test**, offered at the plan-review gate every time (the "Approved + stress-test" option), before execution.\n'),
        (DESIGN, '      {"label": "Approved + stress-test (Recommended)", "description": "Spec looks good. Run an adversarial stress-test before writing the plan"},\n'),
        (DESIGN, " Skip stress-test and proceed to writing", " Proceed to writing"),
        (DESIGN, ("- **Approved + stress-test** ", "- **Approved** ")),
        (DESIGN, "<!-- Canonical 3-option stress-test gate: keep identical to writing-plans/SKILL.md -->\n\n"),
        (DESIGN, " It runs even when your partner may pick stress-test at the gate: the builder check catches gaps, stress-test interrogates decisions."),
        (DESIGN, "the spec-review gate and its stress-test option remain", "the spec-review gate remains"),
        (DESIGN, '- The stress-test offer is in the spec-review gate above (the "Approved + stress-test" option). There is no separate stress-test prompt.\n'),
        (DESIGN, " (after stress-test, if selected)"),
        (DESIGN, " besides stress-test (offered at the gate) and writing-plans", " besides writing-plans"),
        ("skills/stress-test/SKILL.md", ("description: ", "\n---\n\n# "), "description: Use when your human partner asks for this skill by name"),
    ],
    # Must then fail: checking-starts. It shows that the checking skill starts because of these lines. It does not
    # show a handover from debugging: the checking skill often starts before the debugging skill.
    "us-session-bug-midway": [
        ("skills/systematic-debugging/SKILL.md",
         "   - Before claiming the fix works, run the `beads-superpowers:verification-before-completion` skill: evidence before claims.\n"),
        ("skills/systematic-debugging/SKILL.md", "- **verification-before-completion**: verify the fix before claiming success.\n"),
        ("skills/verification-before-completion/SKILL.md", ("description: ", "\n---\n\n# "), "description: Use when your human partner asks for this skill by name"),
        ("skills/verification-before-completion/SKILL.md", "- **systematic-debugging**: verify the fix worked before claiming success.\n"),
        (FINISH, "- **verification-before-completion**: tests must pass before merge options are presented.\n"),
        (FINISH, " (see `verification-before-completion`)"),
        ("skills/brainstorming/SKILL.md", " (`verification-before-completion`)"),
        ("skills/document-release/SKILL.md", "- **verification-before-completion:** docs audit is part of completion verification\n"),
        ("skills/document-release/SKILL.md", " (`beads-superpowers:verification-before-completion`)"),
        ("skills/requesting-code-review/SKILL.md", "- **verification-before-completion:** code review is pre-completion evidence\n"),
        ("skills/requesting-code-review/code-reviewer.md", " (`verification-before-completion`)"),
    ],
    # Must then fail: finish-starts, and with it review-before-finish.
    "us-session-build-here": [
        ("skills/executing-plans/SKILL.md", "- **REQUIRED SUB-SKILL:** Use beads-superpowers:finishing-a-development-branch. It owns the **Land the Plane** session close (`bd close`, then only a push your partner approved, `git status`).\n"),
        (FINISH, ("description: ", "\n---\n\n# "), "description: Use when your human partner asks for this skill by name"),
        ("skills/verification-before-completion/SKILL.md", ' Landing the plane or finishing a branch? Invoke beads-superpowers:finishing-a-development-branch first (if not already loaded), because it owns Land the Plane and this claim-consent step.'),
        ("skills/executing-plans/references/example-workflow.md", "Using beads-superpowers:finishing-a-development-branch.\n"),
    ],
    # Must then fail: docs-check-starts and docs-check-before-the-question.
    "us-session-finish": [
        (FINISH, ("\n### Step 3.5: Docs-Audit Gate\n", "\n### Step 4: Present Options\n")),
        (FINISH, "- **document-release**: invoked by Step 3.5 (Docs-Audit Gate) before merge/PR options.\n"),
        ("skills/document-release/SKILL.md", ("description: ", "\n---\n\n# "), "description: Use when your human partner asks for this skill by name"),
        ("skills/document-release/SKILL.md", "- **finishing-a-development-branch:** its Step 3.5 docs-audit gate invokes this skill before merge/PR options\n"),
        ("skills/verification-before-completion/SKILL.md", "- **document-release**: docs audit is part of completion evidence.\n"),
    ],
}


def cut(text, name, what, new=""):
    for marker in (what,) if isinstance(what, str) else what:
        if text.count(marker) != 1:
            sys.exit(f"breaks: {name}: found {text.count(marker)} times, not once: {marker.strip()!r}")
    if isinstance(what, str):
        return text.replace(what, new)
    start, end = text.index(what[0]), text.index(what[1])
    if start > end:
        sys.exit(f"breaks: {name}: the end comes before the start: {what[0].strip()!r}")
    return text[:start] + new + text[end:]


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
    for name, *change in BREAKS[session]:
        text = new[name] if name in new else (root / name).read_text(encoding="utf-8")
        new[name] = cut(text, name, *change)
    for name, text in new.items():
        (root / name).write_text(text, encoding="utf-8")


main()
