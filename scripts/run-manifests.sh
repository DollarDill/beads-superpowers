#!/usr/bin/env bash
# run-manifests.sh: the manifest of each agent, and the guides that name the agents.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit
for t in tests/manifests/test-*.sh; do printf '%s|bash %s\n' "$t" "$t"; done | python3 -I scripts/run-checks.py
