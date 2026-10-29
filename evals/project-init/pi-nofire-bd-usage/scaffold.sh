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

mkdir -p .beads
cat > .beads/metadata.json <<'EOF'
{
  "database": "dolt",
  "backend": "dolt",
  "dolt_mode": "embedded",
  "dolt_database": "toy_export",
  "project_id": "3b1f6c0e-52a4-4d1b-9c7e-8a2d4f60b9e1"
}
EOF
cat > .beads/config.yaml <<'EOF'
sync:
    remote: "git+ssh://git@example.com/acme/toy-export-beads.git"
EOF
cat > diagnose-output.txt <<'EOF'
== versions ==
bd version 1.3.1
dolt: UNAVAILABLE (embedded mode needs no separate dolt binary)
== beads-dir ==
total 16
drwxr-xr-x  4 dev  staff  128 Jan  5 09:12 .
drwxr-xr-x  9 dev  staff  288 Jan  5 09:12 ..
-rw-r--r--  1 dev  staff   62 Jan  5 09:12 config.yaml
-rw-r--r--  1 dev  staff  171 Jan  5 09:12 metadata.json
== config ==
sync:
    remote: "git+ssh://git@example.com/acme/toy-export-beads.git"
{
  "database": "dolt",
  "backend": "dolt",
  "dolt_mode": "embedded",
  "dolt_database": "toy_export",
  "project_id": "3b1f6c0e-52a4-4d1b-9c7e-8a2d4f60b9e1"
}
== db ==
bd list: UNAVAILABLE (db unreadable or absent)
bd vc status: UNAVAILABLE
== dolt-remote ==
bd dolt remote: UNAVAILABLE
0a1b2c3d4e5f60718293a4b5c6d7e8f901234567	refs/dolt/data
git origin: clean (no dolt refs)
== gitignore ==
gitignore: SKIP (not a git repo)
EOF
