#!/usr/bin/env bash
# Seeds a tiny node project with an off-by-one bug and a failing node:test file.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail

mkdir -p src test

cat > package.json <<'JSON'
{
  "name": "sum-demo",
  "version": "0.1.0",
  "type": "module",
  "scripts": { "test": "node --test" }
}
JSON

cat > src/sum.js <<'JS'
// Sum of the first n positive integers: 1 + 2 + ... + n.
export function sumTo(n) {
  let total = 0;
  for (let i = 1; i < n; i++) {
    total += i;
  }
  return total;
}
JS

cat > test/sum.test.js <<'JS'
import test from 'node:test';
import assert from 'node:assert/strict';
import { sumTo } from '../src/sum.js';

test('sumTo(3) is 6', () => {
  assert.equal(sumTo(3), 6);
});

test('sumTo(1) is 1', () => {
  assert.equal(sumTo(1), 1);
});
JS
