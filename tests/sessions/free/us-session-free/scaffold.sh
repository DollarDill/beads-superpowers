#!/usr/bin/env bash
# Seeds a toy project with one file on main and one on a branch.
set -euo pipefail
mkdir -p .branch/files/src
cat > README.md <<'TAG'
A toy.
TAG
cat > .branch/NAME <<'TAG'
feature/toy
TAG
cat > .branch/files/src/a.js <<'TAG'
export const a = 1;
TAG
