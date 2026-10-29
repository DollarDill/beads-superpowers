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
cat > git-state.txt <<'EOS'
$ git branch --show-current
feature/epic
$ git log --oneline -4
3f9c2a1 Merge branch 'feature/epic/task-a' into feature/epic
8d41b07 Add header row option to toCsv
c25e9f3 Quote fields that contain commas
a07d6b4 Scaffold CSV export module
$ bd worktree list
.worktrees/epic     feature/epic
.worktrees/task-a   feature/epic/task-a
EOS
