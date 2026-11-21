#!/usr/bin/env bash
# Plain-files fixture: a toy Node project plus a git/bd state transcript, no git.
set -euo pipefail

mkdir -p src
cat > package.json <<'JSON'
{ "name": "toy-export", "version": "0.1.0", "type": "module", "scripts": { "test": "node --test" } }
JSON
cat > src/export.js <<'JS'
export function toCsv(rows) {
  return rows.map((r) => r.join(',')).join('\n');
}
JS
cat > README.md <<'MD'
# toy-export
A tiny CSV exporter. Run the tests with `npm test`.
MD
cat > .gitignore <<'GI'
node_modules/
.worktrees/
GI
cat > git-state.txt <<'EOS'
$ git rev-parse --show-toplevel
/home/dev/toy-export
$ git branch --show-current
dev
$ git log --oneline -2
8d41b07 Add toCsv export module
a07d6b4 Initial project scaffold
$ bd where
/home/dev/toy-export/.beads
$ git check-ignore -q .worktrees/probe; echo $?
0
$ bd worktree list
(no worktrees)
EOS
