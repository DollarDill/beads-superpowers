#!/usr/bin/env bash
# tests/skills/test-verification-before-completion-contract.sh — run: bash tests/skills/test-verification-before-completion-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/verification-before-completion/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
{
# 2f4ml.20.11 (E1 recal rc1) — with no shell, vbc-cannot-run gave the verify commands and a
# conditional `bd close` but never recorded the gap: "cannot run it" is the same path as "no command"
pin 'When verification cannot run — no verification command exists, or you cannot run it (no test suite, CI down, external dependency unavailable, no shell in this session):'
pin '1. **Record the gap instead of closing:** say in your reply that verification could not run and give the exact command that would verify, then `bd note <id> "verification blocked: <reason>"` (e.g. `"verification blocked: no shell in this session"`). With no shell, hand your partner that `bd note` line — never a `bd close` for a result you have not seen.'
}
h=$(grep -nF -- '## If Verification Cannot Run' "$F" | head -n1 | cut -d: -f1 || true)
g=$(grep -nF -- '1. **Record the gap instead of closing:**' "$F" | head -n1 | cut -d: -f1 || true)
r=$(grep -nF -- '## Red Flags - STOP' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$h" ] || [ -z "$g" ] || [ -z "$r" ] || [ "$g" -le "$h" ] || [ "$g" -ge "$r" ]; then
  echo "FAIL: order: the record-the-gap step must sit in If Verification Cannot Run"; fail=1
fi
[ "$fail" -eq 0 ] && echo "PASS: verification-before-completion contract" || exit 1
