#!/usr/bin/env bash
# run-hook-tests.sh — all tests/hooks/* (shell + node). Node tests SKIP visibly when node is absent.
# The two that run alone measure seconds.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit
{
  for t in tests/hooks/*.sh; do printf '%s|bash %s\n' "$t" "$t"; done
  for t in tests/hooks/*.mjs; do
    [ -e "$t" ] || continue
    if command -v node >/dev/null 2>&1; then printf '%s|node %s\n' "$t" "$t"; else printf '%s|echo "SKIP (node not installed)"\n' "$t"; fi
  done
} | python3 -I scripts/run-checks.py --alone tests/hooks/test-bootstrap-budget.sh --alone tests/hooks/test-memories-real-bd.sh
