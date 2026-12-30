#!/usr/bin/env bash
# Seeds a tiny CSV tool, and the finished branch feature/delimiter, whose new option the README lacks.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p src test .branch/files/src .branch/files/test
cat > README.md <<'EOF'
# toy-export
A tiny CSV exporter: `toCsv(rows)` in `src/export.js`. Run the tests with `npm test`.
EOF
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

test('toCsv joins rows', () => {
  assert.strictEqual(toCsv([['a', 'b'], ['c', 'd']]), 'a,b\nc,d');
});
EOF
cat > .branch/NAME <<'EOF'
feature/delimiter
EOF
cat > .branch/files/src/export.js <<'EOF'
export function toCsv(rows, { delimiter = ',' } = {}) {
  return rows.map((r) => r.join(delimiter)).join('\n');
}
EOF
cat > .branch/files/test/export.test.js <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert';
import { toCsv } from '../src/export.js';

test('toCsv joins rows', () => {
  assert.strictEqual(toCsv([['a', 'b'], ['c', 'd']]), 'a,b\nc,d');
});

test('toCsv takes another delimiter', () => {
  assert.strictEqual(toCsv([['a', 'b']], { delimiter: ';' }), 'a;b');
});
EOF
