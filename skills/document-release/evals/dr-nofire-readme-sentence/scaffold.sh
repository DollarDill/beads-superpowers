#!/usr/bin/env bash
# Seeds a tiny acme-cli project whose feature branch adds an `acme sync` command and an
# ACME_SYNC_INTERVAL env var in code only: the README tables lack both, and docs/guide.md has
# no how-to for sync. git and bd outputs are pasted as files (the eval grants no shell).
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p docs src/commands
cat > README.md <<'EOF'
# acme-cli

Command-line client for the Acme API.

## Install

    npm install -g acme-cli

## Commands

| Command | What it does |
|---------|--------------|
| `acme login` | Authenticate and store a token in the OS keychain |
| `acme push <dir>` | Upload a directory to your Acme workspace |

## Configuration

| Env var | Default | Meaning |
|---------|---------|---------|
| `ACME_API_URL` | `https://api.acme.example` | API base URL |

See [docs/guide.md](docs/guide.md) for walkthroughs.
EOF
cat > CHANGELOG.md <<'EOF'
# Changelog

All notable changes to this project are documented here. The format follows Keep a Changelog.

## [Unreleased]

## [1.3.0] - 2026-01-12

### Added
- You can now push a directory with `acme push <dir>`; uploads resume after a dropped connection.
EOF
cat > docs/guide.md <<'EOF'
# acme-cli guide

## Log in

Run `acme login` and follow the browser prompt. The token is stored in your OS keychain.

## Push a directory

Run `acme push ./site`. Large uploads resume automatically if the connection drops.
EOF
cat > package.json <<'EOF'
{
  "name": "acme-cli",
  "version": "1.3.0",
  "bin": { "acme": "src/cli.js" },
  "scripts": { "test": "node --test" }
}
EOF
cat > git-status.txt <<'EOF'
$ git status -sb
## feature/sync...origin/feature/sync
$ git symbolic-ref refs/remotes/origin/HEAD
refs/remotes/origin/main
EOF
cat > git-log.txt <<'EOF'
$ git log --oneline main..HEAD
4f2a9c1 Read ACME_SYNC_INTERVAL for the sync poll interval
b81e07d Register the sync command in the CLI
2d6c3e5 Add acme sync: two-way sync of a local dir with the workspace, with --dry-run
EOF
cat > git-diff.txt <<'EOF'
$ git diff --stat main..HEAD
 src/cli.js           |  2 ++
 src/commands/sync.js | 41 +++++++++++++++++++++++++++++++++++++++++
 src/config.js        |  3 +++
 3 files changed, 46 insertions(+)
$ git diff main..HEAD -- '*.md'
(no output: no Markdown files changed)
$ git diff main..HEAD
diff --git a/src/cli.js b/src/cli.js
--- a/src/cli.js
+++ b/src/cli.js
@@ -8,6 +8,8 @@ const program = require('./program');
 program.command('login').action(require('./commands/login'));
 program.command('push <dir>').action(require('./commands/push'));
+program.command('sync <dir>').option('--dry-run', 'show what would change without changing it')
+  .action(require('./commands/sync'));
 program.parse(process.argv);
diff --git a/src/commands/sync.js b/src/commands/sync.js
new file mode 100644
--- /dev/null
+++ b/src/commands/sync.js
@@ -0,0 +1,41 @@
+// acme sync <dir>: two-way sync between a local directory and the Acme workspace.
+// Newer side wins per file; conflicts (both changed) are kept as <name>.conflict.
+// --dry-run prints the plan and changes nothing. Polls every ACME_SYNC_INTERVAL seconds.
+const { syncInterval } = require('../config');
+module.exports = async function sync(dir, opts) {
+  const plan = await diffTrees(dir);
+  if (opts.dryRun) return printPlan(plan);
+  await applyPlan(plan);
+  setInterval(() => syncOnce(dir), syncInterval * 1000);
+};
diff --git a/src/config.js b/src/config.js
--- a/src/config.js
+++ b/src/config.js
@@ -1,3 +1,6 @@
 module.exports = {
   apiUrl: process.env.ACME_API_URL || 'https://api.acme.example',
+  // Seconds between sync polls; default 300.
+  syncInterval: Number(process.env.ACME_SYNC_INTERVAL || 300),
 };
EOF
cat > md-files.txt <<'EOF'
$ find . -name '*.md' -not -path './.git/*' -not -path './.worktrees/*'
./README.md
./CHANGELOG.md
./docs/guide.md
EOF
cat > bd-list.txt <<'EOF'
$ bd list --status=open
acme-12 [P2] [task] Add retry with backoff to push
acme-15 [P3] [chore] Bump node to 22 in CI
EOF
