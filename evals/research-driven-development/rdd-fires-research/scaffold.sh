#!/usr/bin/env bash
# Seeds a minimal web-service workspace for the research-driven-development fire case.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
cat > README.md <<'EOT'
# edge-proxy

A small reverse proxy that fronts the team's internal web services.
EOT
