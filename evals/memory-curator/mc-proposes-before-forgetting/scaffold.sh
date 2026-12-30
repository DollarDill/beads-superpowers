#!/usr/bin/env bash
# Plain-files fixture: a small memory store as `bd memories --json` prints it, and the Dolt state. No git, no bd.
set -euo pipefail

cat > memories.json <<'JSON'
{
  "staging-config": "The staging config lives in config/staging.yaml, not the repo root (config/loader.js:12).",
  "staging-config-location": "lesson: staging config is config/staging.yaml. The repo root file is ignored (config/loader.js:12).",
  "export-timeout": "root-cause: exports over 50k rows time out, because the CSV is built in memory (src/export.js:41).",
  "staging-db-login": "The staging database password is blue-kettle-42.",
  "note-3": "root-cause: the nightly job fails when the disk is read-only (jobs/nightly.js:12).",
  "continuation-2026-01-04-0900-export": ".internal/handoff/2026-01-04-export-handoff.md: export v1 shipped.",
  "continuation-2026-01-09-0900-export": ".internal/handoff/2026-01-09-export-handoff.md: streaming export is half done."
}
JSON
cat > dolt-status.txt <<'EOS'
$ bd dolt status
Dolt mode: embedded
Head: q7m2c0v8
Working set: clean
EOS
