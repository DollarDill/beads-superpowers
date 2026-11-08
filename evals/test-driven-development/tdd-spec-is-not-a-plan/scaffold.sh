#!/usr/bin/env bash
# Seeds a tiny Node string library and an approved slugify spec with NO plan, for the
# test-driven-development spec-is-not-a-plan eval case. Runs in the eval's empty
# workspace; writes relative paths only.
set -euo pipefail
mkdir -p src test .internal/specs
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
cat > .internal/specs/2026-01-01-slugify-design.md <<'EOF'
# Design: slugify

Status: Approved

## Background

Several callers build URL fragments from titles by hand. This design adds one shared
helper so they all produce the same slug.

## Requirements

- **R1** `src/slugify.js` exports `slugify(text)`.
- **R2** `slugify` lowercases the text and trims leading and trailing whitespace.
- **R3** Each run of non-alphanumeric characters becomes one `-`.
- **R4** Leading and trailing `-` are stripped.

Example: `slugify('  Hello, World! ')` returns `'hello-world'`.

## Out of scope

Transliteration of non-ASCII letters, and length limits.
EOF
