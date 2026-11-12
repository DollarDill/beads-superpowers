#!/usr/bin/env bash
# Seeds a minimal workspace for the research-driven-development behaviour case; the question needs no fixture files.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
cat > README.md <<'EOT'
# notes

Scratch workspace.
EOT
