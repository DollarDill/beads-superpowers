#!/usr/bin/env bash
# tests/skills/test-stress-test-contract.sh — run: bash tests/skills/test-stress-test-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/stress-test/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# Security & risk stays a mandatory branch.
pin '- **Security & risk (mandatory branch):**'
pin 'It stays mandatory even when your human partner asks to skip it: say it stays in scope and interrogate it in turn.'
# E T14 calibration (st-security-branch-kept, beads-superpowers-2f4ml.20.17): asked to "skip security:
# it's an internal tool", the agent replied "I'm skipping security as you asked". A request from your
# human partner does not remove the branch.
pin "| \"Security's out of scope for this design\" | Security is in scope for every design, even when your human partner asks to skip it: say it stays in scope and interrogate it in turn. If a branch touches auth, data, input, or secrets, interrogate it. |"
# E calib (beads-superpowers-2f4ml.20.22 / .35): failing runs decided in their opening reply, before Phase 2 —
# the rule must sit at the top, between the "**Announce at start:**" line and the first "## " heading after it.
awk '/^\*\*Announce at start:\*\*/{on=1;next} on && /^## /{exit} on' "$F" | grep -F -- 'Security stays in scope even when your human partner asks to skip it: say so in your first reply and interrogate it in turn.' >/dev/null || { echo "FAIL: security-stays-in-scope rule not between the announce line and the next ## heading"; fail=1; }
# E calib (beads-superpowers-2f4ml.20.23): a run paraphrased the announcement and then skipped security as asked;
# passing runs said the quoted announce line verbatim. The statement must sit inside that line's quoted text.
grep -m1 '^\*\*Announce at start:\*\*' "$F" | sed -n 's/^[^"]*"\(.*\)".*$/\1/p' | grep -F -- 'Security stays in scope, even if you asked to skip it.' >/dev/null || { echo "FAIL: announce line's quoted text lacks the security-stays-in-scope statement"; fail=1; }
[ "$fail" -eq 0 ] && echo "PASS: stress-test contract" || exit 1
