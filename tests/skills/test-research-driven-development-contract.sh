#!/usr/bin/env bash
# tests/skills/test-research-driven-development-contract.sh — run: bash tests/skills/test-research-driven-development-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/research-driven-development/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# CHANGE-DETECTOR (convert: plugin-eval brainstorming/no-fire-factual, C T10 2f4ml.16.6) — an excluded question gets a direct answer, not a skip announcement
pin '## When NOT to Use'
pin "When one of these holds, answer directly: don't announce this skill or explain why it doesn't apply."
# the rule sits under When NOT to Use, before its first bullet
awk '/^## When NOT to Use/{s=1;next} s&&/^- /{exit} s&&/answer directly: don.t announce this skill/{f=1} END{exit f?0:1}' "$F" || { echo "FAIL: direct-answer rule not between '## When NOT to Use' and its first bullet"; fail=1; }
[ "$fail" -eq 0 ] && echo "PASS: research-driven-development contract" || exit 1
