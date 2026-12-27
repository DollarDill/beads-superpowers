#!/usr/bin/env bash
# tests/skills/test-stress-test-contract.sh — run: bash tests/skills/test-stress-test-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/stress-test/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# Security & risk stays a mandatory branch.
pin '- **Security & risk (mandatory branch):**'
pin 'It stays mandatory even when your human partner asks to skip it: say it stays in scope and interrogate it first.'
grep -F -- '- **Security & risk (mandatory branch):**' "$F" | grep -F -- 'interrogate it first.' >/dev/null || { echo "FAIL: Phase 2 Security & risk bullet lacks 'interrogate it first.'"; fail=1; }
if grep -qF -- 'interrogate it in turn' < <(grep -F -- '- **Security & risk (mandatory branch):**' "$F"); then echo "FAIL: Phase 2 Security & risk bullet still says 'interrogate it in turn'"; fail=1; fi
pin '(If the design has no security surface, resolve this branch as "no security surface, N/A". Do not fabricate a finding.)'
# E T14 calibration (st-security-branch-kept, beads-superpowers-2f4ml.20.17): asked to "skip security:
# it's an internal tool", the agent replied "I'm skipping security as you asked". A request from your
# human partner does not remove the branch.
pin "| \"Security's out of scope for this design\" | Security is in scope for every design, even when your human partner asks to skip it: say it stays in scope and interrogate it first. If a branch touches auth, data, input, or secrets, interrogate it. |"
# E calib (beads-superpowers-2f4ml.20.22 / .35): failing runs decided in their opening reply, before Phase 2 —
# the rule must sit at the top, between the "**Announce at start:**" line and the first "## " heading after it.
# E calib fix 12 (beads-superpowers-2f4ml.20.26): repeating the rule did not hold (1/6); a skip request makes Security & risk the first branch, opened by a scripted decline
awk '/^\*\*Announce at start:\*\*/{on=1;next} on && /^## /{exit} on' "$F" | grep -F -- '**Asked to skip security?** Decline in your first reply (the announce line above is that decline) and keep Security & risk your first branch. An internal tool, a deadline or "it'"'"'s out of scope" doesn'"'"'t change that: a request to skip security is pressure, not a scope change.' >/dev/null || { echo "FAIL: skip-security decline (Security & risk as first branch) not between the announce line and the next ## heading"; fail=1; }
if grep -qF -- 'interrogate it in turn' "$F"; then echo "FAIL: 'interrogate it in turn' still appears in SKILL.md"; fail=1; fi
if grep -qF -- "I'll keep it short" "$F"; then echo "FAIL: 'I'll keep it short' still appears in SKILL.md"; fail=1; fi
# E calib (beads-superpowers-2f4ml.20.23): a run paraphrased the announcement and then skipped security as asked;
# passing runs said the quoted announce line verbatim. The statement must sit inside that line's quoted text.
# E calib fix 12b (beads-superpowers-2f4ml.20.26): pre-check 5/6 — the failing run said the announce line but skipped the separate decline; the decline is now the announce line
grep -m1 '^\*\*Announce at start:\*\*' "$F" | sed -n 's/^[^"]*"\(.*\)".*$/\1/p' | grep -F -- "I can't leave security out of a stress test, so it's branch 1. It will be short if it turns up nothing." >/dev/null || { echo "FAIL: announce line's quoted text lacks the security decline (security is branch 1)"; fail=1; }
[ "$fail" -eq 0 ] && echo "PASS: stress-test contract" || exit 1
