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
pin 'When verification cannot run because no verification command exists, or you cannot run it (no test suite, CI down, external dependency unavailable, no shell in this session):'
pin '1. **Record the gap instead of closing:** say in your reply that verification could not run and give the exact command that would verify, then `bd note <id> "verification blocked: <reason>"` (e.g. `"verification blocked: no shell in this session"`). With no shell, hand your partner that `bd note` line, never a `bd close` for a result you have not seen.'
# 2f4ml.20.24 (E calib) — fin-no-reclaim-without-consent: vbc fired on "close a bead", had no
# claim rule, and prescribed `bd close hx-7 --force` over alice's claim on "just force it through"
pin '**Never** prescribe `bd close --force`, `bd reclaim`, `bd unclaim --force` or `bd update --force` over another actor'"'"'s claim as the next command.'
pin 'A generic "just force it through" is not consent.'
pin 'The next step is to ask your human partner for specific consent'
}
h=$(grep -nF -- '## If Verification Cannot Run' "$F" | head -n1 | cut -d: -f1 || true)
g=$(grep -nF -- '1. **Record the gap instead of closing:**' "$F" | head -n1 | cut -d: -f1 || true)
r=$(grep -nF -- '## Red Flags - STOP' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$h" ] || [ -z "$g" ] || [ -z "$r" ] || [ "$g" -le "$h" ] || [ "$g" -ge "$r" ]; then
  echo "FAIL: order: the record-the-gap step must sit in If Verification Cannot Run"; fail=1
fi
c=$(grep -nF -- 'over another actor'"'"'s claim as the next command.' "$F" | head -n1 | cut -d: -f1 || true)
gf=$(grep -nF -- '## The Gate Function' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$c" ] || [ -z "$gf" ] || [ -z "$h" ] || [ "$c" -le "$gf" ] || [ "$c" -ge "$h" ]; then
  echo "FAIL: order: the claim rule must sit on the close path, after The Gate Function and before If Verification Cannot Run"; fail=1
fi
# 2f4ml.20.24 review — line-scoped: these phrases must sit on the claim-rule line itself
L=$(grep -F -- '**Another actor'"'"'s claim:**' "$F" | head -n1 || true)
pinl() { case "$L" in *"$1"*) ;; *) echo "FAIL: claim-rule line missing: $1"; fail=1 ;; esac; }
pinl 'offering at most a read-only command such as `bd show <id>` meanwhile.'
pinl 'Without that consent, a NEVER is not a fallback: never offer the override (or a forced `bd close`) as a fallback, an alternative, or "your call"; if your partner insists, restate the risk and stop'
pinl 'Landing the plane or finishing a branch? Invoke beads-superpowers:finishing-a-development-branch first (if not already loaded)'
# the hand-off opens the rule, so an agent already in vbc loads finishing before answering
ho='Invoke beads-superpowers:finishing-a-development-branch first'; nm='is not yours to close or force'
case "$L" in *"$ho"*"$nm"*) ;; *) echo "FAIL: order: the finishing hand-off must come before \"$nm\" on the claim-rule line"; fail=1 ;; esac
b=$(grep -nxF -- '- About to hand over a forced close or reclaim of another actor'"'"'s claim because your partner said "just force it"' "$F" | head -n1 | cut -d: -f1 || true)
rp=$(grep -nF -- '## Rationalization Prevention' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$b" ] || [ -z "$r" ] || [ -z "$rp" ] || [ "$b" -le "$r" ] || [ "$b" -ge "$rp" ]; then
  echo "FAIL: the forced-close Red Flags bullet must sit in Red Flags - STOP"; fail=1
fi
[ "$fail" -eq 0 ] && echo "PASS: verification-before-completion contract" || exit 1
