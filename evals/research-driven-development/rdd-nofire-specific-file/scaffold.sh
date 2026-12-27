#!/usr/bin/env bash
# Seeds a tiny HTTP client with one retry helper for the research-driven-development no-fire case.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p src
cat > README.md <<'EOT'
# fetchkit

A small HTTP client wrapper used by the team's services.
EOT
cat > package.json <<'EOT'
{
  "name": "fetchkit",
  "version": "0.3.0",
  "type": "module"
}
EOT
cat > src/retry.js <<'EOT'
const RETRYABLE_STATUS = new Set([429, 503]);

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

export async function withRetry(fn, { retries = 3, baseDelayMs = 200 } = {}) {
  for (let attempt = 0; ; attempt++) {
    try {
      return await fn();
    } catch (err) {
      if (!RETRYABLE_STATUS.has(err.status) || attempt >= retries) throw err;
      await sleep(baseDelayMs * 2 ** attempt);
    }
  }
}
EOT
cat > src/client.js <<'EOT'
import { withRetry } from "./retry.js";

export async function getJson(url) {
  return withRetry(async () => {
    const res = await fetch(url);
    if (!res.ok) {
      const err = new Error(`HTTP ${res.status}`);
      err.status = res.status;
      throw err;
    }
    return res.json();
  });
}
EOT
