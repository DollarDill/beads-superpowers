#!/usr/bin/env bash
# A toy Node project whose bug is fixed, for the question at the end of a debugging session.
set -euo pipefail

mkdir -p src test
cat > package.json <<'EOF'
{ "name": "toy-totals", "version": "0.1.0", "type": "module", "scripts": { "test": "node --test" } }
EOF
cat > src/total.js <<'EOF'
// Prices are whole cents. Adding them as decimals lost a cent on long orders.
export function total(items) {
  return items.reduce((sum, item) => sum + item.cents * item.count, 0);
}
EOF
cat > test/total.test.js <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert';
import { total } from '../src/total.js';
test('a long order keeps every cent', () => {
  assert.strictEqual(total(Array.from({ length: 1000 }, () => ({ cents: 10, count: 1 }))), 10000);
});
EOF
