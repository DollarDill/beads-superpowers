#!/usr/bin/env bash
# tests/skills/test-write-documentation-contract.sh — run: bash tests/skills/test-write-documentation-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/write-documentation/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
absent() { if grep -qF -- "$1" "$F"; then echo "FAIL: present: $1"; fail=1; fi; }
# shellcheck disable=SC2016  # pins are literal skill text, not expansions
{
# USER DECISION 2026-10-29 (c66d425): no invented version or date. USER DECISION 2026-11-03
# (final B review minor 1, beads-superpowers-2f4ml.13.2): "mark the version as proposed" was a loophole.
pin 'For release notes and CHANGELOG entries, never state a version number or release date you were not given. Head the entry `[Unreleased]` with no date.'
absent 'mark the version as proposed'
}
[ "$fail" -eq 0 ] && echo "PASS: write-documentation contract" || exit 1
