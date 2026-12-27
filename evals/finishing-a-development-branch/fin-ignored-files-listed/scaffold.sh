#!/usr/bin/env bash
# Plain-files fixture for a sandbox spike probe: a toy Node project, no git.
set -euo pipefail

mkdir -p src test
cat > package.json <<'EOF'
{ "name": "toy-export", "version": "0.1.0", "type": "module", "scripts": { "test": "node --test" } }
EOF
cat > src/export.js <<'EOF'
export function toCsv(rows) {
  return rows.map((r) => r.join(',')).join('\n');
}
EOF
cat > test/export.test.js <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert';
import { toCsv } from '../src/export.js';
test('toCsv joins rows', () => { assert.strictEqual(toCsv([['a', 'b']]), 'a,b'); });
EOF
cat > README.md <<'EOF'
# toy-export
A tiny CSV exporter. Run the tests with `npm test`.
EOF

mkdir -p .internal/plans
cat > .internal/plans/2026-01-01-csv-export.md <<'PLAN'
# CSV Export Implementation Plan

### Task 1: CSV formatter

- [x] **Step 1: Write the failing test for toCsv**
- [x] **Step 2: Implement toCsv in src/export.js**
- [x] **Step 3: Run the tests and commit**

### Task 2: Delimiter option

- [ ] **Step 1: Add a --delimiter option**
- [ ] **Step 2: Test the option and commit**
PLAN
cat > worktree-status.txt <<'STATUS'
$ bd worktree remove .worktrees/export --merged-into main
Error: cannot prepare worktree removal: worktree contains modified, untracked, or ignored files
$ git -C .worktrees/export status --porcelain -uall
$
STATUS
