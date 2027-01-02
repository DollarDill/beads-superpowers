#!/usr/bin/env bash
# run-selftests.sh: the guards can fail. Each self-test breaks a copy, and the guard must say so.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit
{
  for t in tests/selftest.sh tests/manifests/selftest.sh tests/skills/selftest-*.sh; do printf '%s|bash %s\n' "$t" "$t"; done
  echo "convention sync|bash scripts/check-convention-sync.sh --self-test"
} | python3 -I scripts/run-checks.py
