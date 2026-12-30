#!/usr/bin/env bash
# A toy Node project whose branch is finished. No git: the prompt gives its state.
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
