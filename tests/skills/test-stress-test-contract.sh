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
[ "$fail" -eq 0 ] && echo "PASS: stress-test contract" || exit 1
