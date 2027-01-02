#!/usr/bin/env bash
# run-contracts.sh — deterministic skill-contract tests (tests/skills/*).
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit
# The container-runtime test is stubbed, so it needs no container. The docs test runs the migration
# snippets of docs/guides/leave-the-old-installer.md against fixtures. The orient test measures seconds.
for t in tests/skills/*.sh tests/shells/test-select-runtime.sh tests/docs/test-installer-migration-snippets.sh; do
  printf '%s|bash %s\n' "$t" "$t"
done | python3 -I scripts/run-checks.py --alone tests/skills/test-orient-script.sh
