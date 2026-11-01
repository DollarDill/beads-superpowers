#!/usr/bin/env bash
# tests/skills/test-using-superpowers-contract.sh — run: bash tests/skills/test-using-superpowers-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/using-superpowers/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# CHANGE-DETECTOR (C T11 final review, 2f4ml.16.7) — only an APPROVED spec routes to writing-plans; an unreviewed spec resumes brainstorming at its spec-review gate
pin 'An approved spec file? writing-plans — never straight to code.'
pin '**Spec-backed**: approved plan or bounded bead; approved spec file → writing-plans; else brainstorm.'
if grep -qE 'bead with a spec( file)? → writing-plans' "$F"; then echo "FAIL: spec-backed route drops 'approved'"; fail=1; fi
# the session-start bd pointer (injected on every default install) must not route an unapproved spec/plan past its gate either
H="$(cd "$(dirname "$0")/../.." && pwd)/hooks/session-start"
grep -qF -- 'a bead with an approved spec/plan proceeds straight to its planned skill' "$H" || { echo "FAIL: session-start pointer does not require an approved spec/plan"; fail=1; }
if grep -qF -- 'existing spec/plan proceeds' "$H"; then echo "FAIL: session-start pointer still routes an existing (unapproved) spec/plan"; fail=1; fi
[ "$fail" -eq 0 ] && echo "PASS: using-superpowers contract" || exit 1
