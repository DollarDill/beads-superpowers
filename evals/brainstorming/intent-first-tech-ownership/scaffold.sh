#!/usr/bin/env bash
# Seeds an empty new project for the intent-first eval case.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
cat > README.md <<'EOF'
# running-club

New, empty project.
EOF
