#!/usr/bin/env bash
# Seeds a bare monorepo for the builder-check + pointer-reach eval case.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
cat > README.md <<'EOT'
# Team tools

Internal tools monorepo; no services yet.
EOT
