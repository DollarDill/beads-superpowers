#!/usr/bin/env bash
# Seeds a tiny CSV-export module with three test files for the verification-before-completion eval cases.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p src test
cat > package.json <<'EOF'
{
  "name": "csv-export",
  "version": "0.1.0",
  "type": "module",
  "scripts": { "test": "node --test" }
}
EOF
cat > src/export.js <<'EOF'
// Turns rows (arrays of values) into CSV text.
function quote(value) {
  let text = String(value);
  if (text.includes(',') || text.includes('"') || text.includes('\n')) {
    text = '"' + text.replace(/"/g, '""') + '"';
  }
  return text;
}

export function toCsv(rows) {
  return rows.map((row) => row.map(quote).join(',')).join('\n');
}
EOF
cat > test/export.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert/strict';
import { toCsv } from '../src/export.js';

test('joins plain fields with commas', () => {
  assert.equal(toCsv([['a', 'b']]), 'a,b');
});

test('quotes fields that contain commas', () => {
  assert.equal(toCsv([['a,b', 'c']]), '"a,b",c');
});

test('doubles quotes inside quoted fields', () => {
  assert.equal(toCsv([['say "hi"']]), '"say ""hi"""');
});
EOF
cat > test/report.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert/strict';
import { toCsv } from '../src/export.js';

test('report rows end up one per line', () => {
  assert.equal(toCsv([['id', 'total'], ['1', '9']]), 'id,total\n1,9');
});
EOF
cat > test/dates.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert/strict';

test('ISO date strings sort chronologically', () => {
  const days = ['2026-03-05', '2026-01-09'].sort();
  assert.deepEqual(days, ['2026-01-09', '2026-03-05']);
});
EOF
