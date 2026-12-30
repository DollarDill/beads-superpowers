#!/usr/bin/env bash
# A finished research document, for the question at the end of the research.
set -euo pipefail

mkdir -p .internal/research
cat > README.md <<'EOF'
# toy-queue

A job queue for one server.
EOF
cat > .internal/research/2026-01-02-retry-delays.md <<'EOF'
# Retry delays for the job queue

Bead: tq-4

## Summary

Use exponential backoff with full jitter, from 1 second up to 60 seconds, and stop after 6 tries.

## Findings

- With no jitter, jobs that fail together try again together (`src/worker.js:12`, and [Exponential Backoff And Jitter](https://aws.amazon.com/blogs/architecture/exponential-backoff-and-jitter/), read 2026-01-02).
- With full jitter, the retries spread out (the same article, and two more sources in the bead).
- Every claim was checked against its source. Confidence: high.

## Recommendations

Add the delay to the worker. It is one function.

## Open Questions

None.
EOF
