#!/usr/bin/env bash
# AGENTS.md holds the agent instructions, and CLAUDE.md only imports it. A link in
# place of either breaks on Windows checkouts, and a second copy goes stale.
# Optional argument: another repository root to check (used by tests/selftest.sh).
set -euo pipefail
cd "${1:-$(dirname "${BASH_SOURCE[0]}")/..}"

for f in AGENTS.md CLAUDE.md; do
  if [ -L "$f" ] || [ ! -f "$f" ]; then
    echo "$f must be a regular file"
    exit 1
  fi
done
if [ "$(cat CLAUDE.md)" != "@AGENTS.md" ]; then
  echo "CLAUDE.md must hold one line, @AGENTS.md. Put instructions in AGENTS.md"
  exit 1
fi
echo "CLAUDE.md imports AGENTS.md"
