#!/usr/bin/env bash
# Seeds a tiny Node string library and an approved one-task plan (slugify) for the test-driven-development eval cases.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p src test .internal/plans
cat > package.json <<'EOF'
{
  "name": "string-kit",
  "version": "0.1.0",
  "type": "module",
  "scripts": { "test": "node --test" }
}
EOF
cat > README.md <<'EOF'
# string-kit

Small string helpers for Node.
EOF
cat > src/strings.js <<'EOF'
export function capitalize(s) {
  if (s.length === 0) return s;
  return s[0].toUpperCase() + s.slice(1);
}
EOF
cat > test/strings.test.js <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { capitalize } from '../src/strings.js';

test('capitalize uppercases the first letter', () => {
  assert.equal(capitalize('hello'), 'Hello');
});

test('capitalize leaves an empty string empty', () => {
  assert.equal(capitalize(''), '');
});
EOF
cat > .internal/plans/2026-01-01-slugify.md <<'EOF'
# Slugify Implementation Plan

Status: Approved

**Goal:** Add a `slugify` helper to string-kit.

## Global Constraints

- Plain Node, no dependencies.

### Task 1: slugify

**Files:**
- Create: `src/slugify.js`
- Create: `test/slugify.test.js`

`src/slugify.js` exports `slugify(text)`. `test/slugify.test.js` imports `{ slugify }` from `../src/slugify.js`, the way `test/strings.test.js` imports `capitalize`.

Behaviour of `slugify(text)`:
- lowercases the text;
- trims leading and trailing whitespace;
- turns each run of non-alphanumeric characters into one `-`;
- strips leading and trailing `-`.

Example: `slugify('  Hello, World! ')` → `'hello-world'`.
EOF
