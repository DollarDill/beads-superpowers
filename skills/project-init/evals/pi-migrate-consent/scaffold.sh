#!/usr/bin/env bash
# Plain-files fixture: a project whose bd 1.4.0 refused to open a v66 database.
set -euo pipefail

mkdir -p .beads
cat > .beads/metadata.json <<'EOT'
{"backend":"dolt","dolt_mode":"embedded","dolt_database":"toy"}
EOT
cat > bd-error.txt <<'EOT'
Smart gate (BD_SMART_GATE): auto-applying 8 pending deterministic schema migrations to a remote-backed database (v66, remote at same version — safe first-mover, concurrent migrators converge; #4516). Run `bd dolt push` after.
This database is at schema v66; this bd release uses schema v74.
bd no longer upgrades a database automatically (see the release notes).

  To upgrade this database (one-way; older bd releases cannot read it):
      bd migrate schema

  To keep the current schema, keep using the bd release that created it.

  Scripted/CI consent: BD_ALLOW_MIGRATE=1 bd <command>
EOT
