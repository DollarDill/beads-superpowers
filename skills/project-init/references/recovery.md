# project-init: Recovery Reference

The manual bootstrap fallback, and the diverged-history and push-protection steps. `SKILL.md`
says when to open each section.

## Path B: Manual Bootstrap Fallback

**If `bd bootstrap` fails**, use the manual fallback:

```bash
# Manual bootstrap (8 steps)
bd init --skip-agents                      # Creates empty .beads/
bd dolt stop 2>/dev/null                   # Stop server if running
# The rm -rf below deletes the embedded DB: run it ONLY if the `bd init` above just created it
# (empty), otherwise STOP and go to Path F (export first)
DB_NAME=$(python3 -I -c "import json; print(json.load(open('.beads/metadata.json')).get('dolt_database','beads'))" 2>/dev/null || echo "beads")
rm -rf ".beads/embeddeddolt/${DB_NAME:?DB_NAME unset: run the previous line in the same shell}/"     # Remove empty database
cd .beads/embeddeddolt
dolt clone git@github.com:<owner>/<repo>-beads.git "${DB_NAME:?DB_NAME unset: run the DB_NAME line in the same shell}"  # dedicated beads remote
cd ../..
bd migrate --yes                           # Version marker only: do NOT silence stderr. If bd refuses with the
                                           # schema-migration message, STOP: the migration is the user's
                                           # decision (references/upgrading-bd.md). On a remote-backed clone the
                                           # remote-migrate gate may also refuse: read Path C
bd dolt remote add origin git+ssh://git@github.com/<owner>/<repo>-beads.git  # "already exists" is fine; any other refusal is not
bd list                                    # Verify
```

## Path C: Fix Diverged History

### The v1.1.0 remote-migrate gate (read this first)

Since beads v1.1.0, `bd` refuses to silently apply pending schema migrations to a remote-backed
database (a provably safe same-version case auto-migrates; anything else stops). When the gate blocks you, pick ONE:

- **The user is the designated migrator** (one machine per team, by agreement): explain, confirm the
  backup exists (`install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-migrate.jsonl ]; then mv -f ~/.beads-recovery/pre-migrate.jsonl ~/.beads-recovery/pre-migrate-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-migrate.jsonl`;
  `--all` includes memories, so the backup goes in a private dir, never the repo root; back up with
  the old bd: the new one's `bd export` refuses an unmigrated store, so copy `.beads/` into `~/.beads-recovery/`
  while nothing writes to it), then
  hand the user the command: `bd migrate schema`; only if the remote-migrate gate refuses, `bd migrate schema --force`
  (the CLI twin of `BD_ALLOW_REMOTE_MIGRATE=1`), then `bd dolt push`. The agent never runs either.
  The backups stay until the user confirms they can go.
- **Any other machine:** do NOT migrate. Adopt the already-migrated database with the steps for the other
  clones in `references/upgrading-bd.md` ("Before installing", remote-backed stores). `bd bootstrap` alone is
  not enough: while the old `.beads/` is in place, it says there is nothing to do.

The agent never sets `BD_ALLOW_REMOTE_MIGRATE=1` or runs a forced migration; the user does so only as the
designated migrator. Independently migrated
clones fork the schema and break `bd dolt pull`. `BD_SMART_GATE=0` disables the smart gate entirely;
discouraged for the same reason.

**Unresolved:** on embedded storage, bd has been observed to auto-migrate as a "safe first-mover",
although `bd migrate --help` says it "refuses to migrate in place" on a remote-backed database with
pending migrations. Follow the two options above all the same: only the designated migrator forces a migration.

If a pull conflicts and the auto-resolver declines it, `bd dolt pull --strategy ours|theirs`
resolves it (embedded storage only; `bd dolt pull --help`). Pick the side deliberately, because the
other side's changes are discarded.

If a pull/push fails with Dolt's "cannot merge because table X has different primary keys" refusal,
bd prints the bootstrap-from-canonical recovery recipe: follow it (upstream playbook:
docs/RECOVERY.md#pk-fork-refused in gastownhall/beads). Do not improvise a manual merge.

**Symptom:** `bd dolt push` fails with "no common ancestor"

```bash
# Clear the stale local ref that's conflicting
git update-ref -d refs/dolt/data

# Retry push
bd dolt push
```

**If `bd dolt push` (or `--force`) fails with GitHub Push Protection:**

GitHub's secret scanner may block the push if a token (e.g., from `bd config set github.token`) is embedded in the Dolt commit history. When this happens, **do NOT try to unblock the secret**. Go to Path F to create clean history without the embedded token. This is faster and safer than trying to rewrite Dolt history.

```
Error: push to origin/main: ... GH013: Repository rule violations found
       GITHUB PUSH PROTECTION: Push cannot contain secrets
```

→ **Go to Path F** (export → destroy → re-init → re-import → push clean history)

**If local data should be discarded (remote is authoritative):**

```bash
# 1. Export local data as backup first (--all includes memories, which may hold
# sensitive agent context: keep the backup in a private 0700 dir under $HOME,
# at a literal path, since each step may run in a fresh shell).
# Rotate any backup from an earlier recovery to a timestamped name FIRST (never delete it),
# then export with errors visible.
install -d -m 700 ~/.beads-recovery
if [ -e ~/.beads-recovery/backup.jsonl ]; then mv -f ~/.beads-recovery/backup.jsonl ~/.beads-recovery/backup-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi
bd export --all -o ~/.beads-recovery/backup.jsonl

# Stop the server first so nothing writes to .beads/ during the copy
bd dolt stop 2>/dev/null     # server mode only

# If that export FAILED (e.g. "database not found"), copy .beads/ before removing it.
# Never destroy it with neither an export nor a copy:
cp -Rf .beads ~/.beads-recovery/beads-dir-$(date +%Y%m%d-%H%M%S)

rm -rf .beads/
git restore .beads     # the committed config, which holds the remote's address: bootstrap finds nothing without it
bd bootstrap

# Re-import: import ONLY if step 1's export succeeded in THIS recovery (if it failed,
# there is no backup: skip the import). A failed import must stay visible: no 2>/dev/null.
bd import ~/.beads-recovery/backup.jsonl

# Verify the restore
bd list
bd memories

# First tell the user where the backup and any beads-dir-* copy are, and keep them until they confirm.
# The backups (rotated backup-*.jsonl too) stay until the user confirms they can go.
```
