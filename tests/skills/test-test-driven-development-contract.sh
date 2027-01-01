#!/usr/bin/env bash
# tests/skills/test-test-driven-development-contract.sh — run: bash tests/skills/test-test-driven-development-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/test-driven-development/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# CHANGE-DETECTOR (convert: plugin-eval tdd-test-first-and-suite, E T11 2f4ml.20, USER DECISION 2026-11-02) — no shell never licenses production code before RED
pin '### Verify RED - Watch It Fail'
pin "**Can't run the test (no shell)?** Give your partner the exact command, name the project's whole-suite command that must pass before you are done, and stop. Production code written before you've seen the failure is the failure."
# E T18 R1 (USER DECISION 2026-11-08): the optional eval tdd-spec-is-not-a-plan was dropped (the bootstrap routes an
# approved spec to writing-plans, so TDD never fires; evals/writing-plans/fires-on-approved-spec scores that route) —
# line 16's rule is pinned here instead.
pin 'A spec is never a `Working from:` target, not even for a one-function change.'
# A red test that the agent did not cause was fixed, or only reported, with no debugging (eval us-session-bug-midway).
# An agent that asked first and had a one-line fix in view then changed the code with no debugging.
pin '**Other tests fail?** Your change broke them: use beads-superpowers:systematic-debugging, and fix them now. They failed before it: ask your partner whether to fix them now or leave them. After a yes, use beads-superpowers:systematic-debugging before you change any code, even when the fix looks like one line.'
# A yes to a one-line fix was cited as a change approved in chat, and debugging was skipped.
pin 'cited as `Working from: the change approved in chat` (not a bug fix: that starts with beads-superpowers:systematic-debugging).'
awk '/^### Verify RED - Watch It Fail/{s=1;next} s&&/^### /{exit} s&&/Can.t run the test \(no shell\)\?/{f=1} END{exit f?0:1}' "$F" || { echo "FAIL: no-shell rule not inside Verify RED"; fail=1; }
[ "$fail" -eq 0 ] && echo "PASS: test-driven-development contract" || exit 1
