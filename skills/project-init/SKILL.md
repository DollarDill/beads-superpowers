---
name: project-init
description: Use when beads/Dolt database initialization fails, when bd commands return errors about missing databases, when setting up beads in a new project, or when recovering from diverged Dolt history, or when bd refuses a database pending a schema migration. Handles fresh init, bootstrap from remote, and recovery workflows.
---

# Project Init: Beads/Dolt Database Setup and Recovery

<!-- Based on gastownhall/beads docs/SYNC_SETUP.md (MIT). Attribution: README "Built on". -->

**Announce at start:** "I'm using the project-init skill to set up or recover the beads database."

## Iron Law: NEVER Run `bd init --force`

```
NEVER run bd init --force (deprecated in v1.0.4). Use the named-intent alternatives: bd init --reinit-local (preserves remote) or bd init --discard-remote (explicit destruction).
```

**Export first, always.** Before `--reinit-local`, `--discard-remote` or any step that deletes or
moves `.beads/`, run `install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-reinit.jsonl ]; then mv -f ~/.beads-recovery/pre-reinit.jsonl ~/.beads-recovery/pre-reinit-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-reinit.jsonl`
(Path F uses its own `backup.jsonl`). Run it even when you expect it to fail: an expected failure is not a failed export. If it fails (e.g. "database not found"), ALSO run `cp -Rf .beads ~/.beads-recovery/beads-dir-$(date +%Y%m%d-%H%M%S)`
(server mode: after `bd dolt stop`).
A failed export is not "nothing to back up". Only then the destructive step. Tell the user where the backup is, and keep it until they confirm it can go.

## Version floor: bd v1.4.0 minimum. NEVER install v1.2.0 or v1.2.1

**Minimum supported: bd v1.4.0.** Check with `bd version` before any init, bootstrap or
recovery, including on a machine you are only *adding* to an existing setup.
Every machine sharing a beads database must run bd v1.4.0 or later: an older bd is upgraded, never "nothing to fix"; never install v1.2.0 or v1.2.1, even to match another machine.

- **Any bd older than 1.4.0: upgrade.** 1.4.0 closes credential-redirect holes: a committed
  `.beads/.env` could copy shell secrets into synced settings, and committed shared config or a
  replicated config row could redirect AI/tracker/Dolt credentials (beads CHANGELOG [1.4.0-rc.1] Security).
- **v1.2.0 and v1.2.1 are poisoned.** They were published by accident and retracted. Running either **once** migrates the local Dolt schema so
  every other bd binary refuses to start. If it happened, back up, upgrade **every** machine to
  the newest bd first, then follow `references/upgrading-bd.md`.
- **Gas City:** before recommending a bd upgrade or handing over `bd migrate schema`,
  run `command gc version` if gc is on PATH (output does not name Gas City, ask the user);
  bd 1.4 needs gc 1.5.2, and bd 1.5 needs gc 1.6.0. Older → stop: the user upgrades gc.

**The schema migration is the user's decision.** Upgrading every machine to bd 1.4.0 is not optional; only the migrate step on an existing store is the user's to type. bd 1.4 and 1.5 refuse a store
that an older bd made until `bd migrate schema`, and the migration is one-way, so:
never run `bd migrate schema` or `bd migrate --force`, and never set `BD_ALLOW_MIGRATE` or `BD_ALLOW_REMOTE_MIGRATE`,
even when a refusal prints them: stop, tell the user, give the backup-first steps.
**Rule: the user types the migrate command themselves, even after agreeing**
(same rule as `bd init --force`): explain, confirm a backup exists, hand over the exact command,
run the safe after-steps once they say they have migrated. Never use an older bd on a migrated store.
**NEVER push from a copy that bd has just changed.** `bd bootstrap` and `bd init --remote` migrate the new copy without asking when the shared database is older: they print `auto-applying`. A push then locks out every machine on the older bd. Stop and tell the user: install the bd that the others run (1.4.0 or newer) and take a new copy, or upgrade them all.

**Back up before any upgrade or setup**, with the bd you have now, into a private dir (plain `bd export` drops memories; this rotates any earlier backup):
`install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-upgrade.jsonl ]; then mv -f ~/.beads-recovery/pre-upgrade.jsonl ~/.beads-recovery/pre-upgrade-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-upgrade.jsonl`; after installing the new bd, `bd export` and `bd backup` refuse an unmigrated store, so
copy `.beads/` there instead while nothing writes to it. Finish `bd dolt push/pull` before installing.
Full procedure (remote-backed stores, after-steps, going back): `references/upgrading-bd.md`.

**Why:** an AI agent destroyed 247 issues with `bd init --force`, after misreading "server can't connect" as "database missing". ONLY a human who explicitly types `bd init --force` may run it. Production-Grade Doctrine: never take a shortcut that accepts catastrophic, irreversible risk.

**A NEVER is not a fallback.** Never offer `bd init --force` or installing v1.2.0/v1.2.1 as a fallback, an alternative, "your call", or something you will rethink given a reason; if your partner insists, restate the risk and stop. They can run it themselves, without your prescription.

| Action | Safe? | Use When |
|--------|-------|----------|
| `bd init` | Yes | Fresh project, no existing .beads/ |
| `bd bootstrap` | Yes | Cloned repo with remote beads data |
| `bd doctor --fix --yes` | Yes (server mode only) | Database exists but seems broken; embedded: see Path D's embedded branch |
| `bd init --force` | **NEVER** | **Deprecated (v1.0.4): do NOT use** |
| `bd init --reinit-local` | Recovery only, export first | Reinitialize local state, preserve remote data |
| `bd init --discard-remote` | Recovery only, export first | Discard remote data and reinitialize (explicit destruction); requires `--destroy-token DESTROY-<prefix>` non-interactively |

## Diagnostic Phase (Always Run First)

Before taking ANY action, run diagnostics:

```bash
bash scripts/diagnose.sh
```

This read-only script prints labeled raw data, with no verdicts and no fixes: `bd`/`dolt` versions, `.beads/` presence, `config.yaml`/`metadata.json`, whether
`bd list`/`bd vc status` work, and any dolt refs on the git remote. Read the `== section ==`
output, then write the diagnosis yourself from the Decision Matrix below:

**Diagnosis:** <one-line read of what the sections above show>
**Path:** <A/B/C/D/E/F, from the Decision Matrix>

Done when: both lines above are written and a single path letter is chosen.

`bd doctor` is NOT part of the script, because `--fix --yes` can change data. Run it only
after you have written the two lines above (bd v1.1.0+ `bd doctor`
also flags migration-content skew vs remote; surface that before any sync work).

## Decision Matrix

"Remote" below always means the configured beads remote (`bd dolt remote list`), not the code
repo's git origin. See "Multi-Repo / Private Beads Remote" below.

| State | Action | Path |
|-------|--------|------|
| No .beads/, no remote data | Fresh init | → Path A |
| No .beads/, remote has dolt refs | Bootstrap from remote | → Path B |
| .beads/ exists, `bd list` works, beads remote matches | Already good | Done |
| .beads/ exists, `bd list` fails | Server mode: `bd doctor --fix --yes`; embedded: Path D's embedded branch | → Path D |
| .beads/ exists, `bd list` works, no beads remote configured | Add remote | → Path E |
| .beads/ exists, push fails "no common ancestor" | Fix diverged history | → Path C |
| .beads/ exists but empty/corrupt, remote has data | Export first (if it fails, copy `.beads/`) + re-bootstrap | → Path F |

## Path A: Fresh Initialization (New Project)

```bash
# 1. Initialize beads (--skip-agents: this plugin already supplies the agent context)
bd init --skip-agents

# 2. Verify
bd list                    # Should work (empty is fine)
bd create "Test bead" -t task -p 4
bd list                    # Should show the test bead
bd close <test-id> --reason "Init verification"
```

Before steps 3 and 4, ask the question of Path E.

```bash
# 3. Add remote (if syncing). RECOMMENDED: a dedicated beads remote (private for public projects),
#    separate from the code repo
bd dolt remote add origin git+ssh://git@github.com/<owner>/<repo>-beads.git

# 4. First push
bd dolt push
```

**Note:** without `--skip-agents`, `bd init` writes and git-adds agent files.
If they already exist, the session-start notice names the remedy.

Done when: `bd list` shows the test bead created and closed, and (if a remote was added) `bd dolt push` succeeds.

## Path B: Bootstrap from Remote (Cloned Repo)

```bash
# 1. Bootstrap (auto-detects remote dolt data)
bd bootstrap

# 2. Verify
bd list                    # Should show existing issues
bd vc status               # Should show branch + commit hash

# After any pull: repair denormalized blocked flags
bd recompute-blocked
```

**If `bd bootstrap` fails:** open `references/recovery.md` for the manual 8-step fallback.

## Path C: Fix Diverged History

When a push is rejected, open `references/recovery.md` for the v1.1.0 remote-migrate gate, the diverged-history fix, and the GitHub push-protection recovery.

## Path D: Database Exists but Broken

Check `dolt_mode` in `.beads/metadata.json` first.

**Server mode:**

```bash
# 1. Run doctor (diagnostics + auto-fix), server mode only
bd doctor --fix --yes

# 2. If doctor fixes it:
bd list                    # Verify

# 3. If still broken, restart the Dolt server (server mode only)
bd dolt stop
bd dolt start
bd list                    # Retry

# 4. If still broken, check circuit breaker (server mode only)
rm -f /tmp/beads-dolt-circuit-*.json
bd dolt stop
bd dolt start
bd list                    # Retry
```

**Embedded mode (default):** full `bd doctor` diagnostics need server mode (`bd doctor --help`:
embedded supports only `--check=artifacts`, `--check=conventions`, `--check=pollution`). Run those,
then check state:

```bash
bd doctor --check=artifacts
bd doctor --check=conventions
bd doctor --check=pollution
bd vc status
bd list                    # Retry
```

If `bd list` still fails: Path F when the remote has data, otherwise Path B.

## Path E: Add Remote to Existing Database

Ask first: which remote, and whether to push. No answer means neither.

```bash
# 1. Add the remote. RECOMMENDED: a dedicated beads remote (private for public projects),
#    separate from the code repo
bd dolt remote add origin git+ssh://git@github.com/<owner>/<repo>-beads.git

# 2. Push to establish remote
bd dolt push

# 3. Verify
git ls-remote git+ssh://git@github.com/<owner>/<repo>-beads.git | grep dolt    # Should show refs/dolt/data
```

## Path F: Corrupt Local, Remote Has Data

```bash
# 1. Export what we can (may fail if truly corrupt). --all includes memories,
#    which may hold sensitive agent context: keep the backup in a private (0700) dir
#    under $HOME, at a literal path (each step may run in a fresh shell).
#    Rotate any backup from an earlier recovery to a timestamped name FIRST (never delete it),
#    then export with errors visible.
install -d -m 700 ~/.beads-recovery
if [ -e ~/.beads-recovery/backup.jsonl ]; then mv -f ~/.beads-recovery/backup.jsonl ~/.beads-recovery/backup-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi
bd export --all -o ~/.beads-recovery/backup.jsonl

# 2. Stop the server so nothing writes to .beads/ during the copy
bd dolt stop 2>/dev/null     # server mode only

# 3. If that export FAILED (e.g. "database not found"), copy .beads/ before removing it.
#    Never destroy it with neither an export nor a copy:
cp -Rf .beads ~/.beads-recovery/beads-dir-$(date +%Y%m%d-%H%M%S)

# 4. Remove and re-bootstrap
rm -rf .beads/
git restore .beads     # the committed config, which holds the remote's address: bootstrap finds nothing without it
bd bootstrap

# 5. Verify
bd list
bd vc status

# 6. Re-import: import ONLY if step 1's export succeeded in THIS recovery (if it failed,
#    there is no backup: skip the import). No 2>/dev/null, as a failed import must be visible.
bd import ~/.beads-recovery/backup.jsonl

# 7. Verify the restore
bd list
bd memories

# 8. First tell the user where the backup and any beads-dir-* copy are, and keep them until they confirm.
#    The backups (rotated backup-*.jsonl too) stay until the user confirms they can go.
```

## Multi-Repo / Private Beads Remote

The Dolt remote is independent of the code repo's git origin: point it anywhere.
**Choose a dedicated beads remote (a separate, private git repo) when:** the code repo
is public and beads will hold anything non-public (strategy, unreleased plans, candid
notes). Dolt history keeps deleted rows, so a public remote makes the full history public. **Same-repo is an explicit opt-in** for private/throwaway projects (bd
refuses a `bd dolt remote add` URL matching the git origin without
`--allow-git-origin`).

**Setup (existing local database):**

Ask the question of Path E first, and whether to create the repository. No answer means no repository.

A new repo needs a first commit **before** the first `bd dolt push`, which otherwise fails with "git remote has no branches":

```bash
gh repo create <owner>/<project>-beads --private --add-readme
```

Then add the remote and push:

```bash
bd dolt remote add origin git+ssh://git@github.com/<owner>/<project>-beads.git
bd dolt push
```

**New-machine bootstrap:**

```bash
bd init --non-interactive --skip-agents --prefix <prefix> --remote "git+ssh://git@github.com/<owner>/<project>-beads.git"
```

This clones the database from the dedicated private remote in one step and persists
`sync.remote`, so no separate `bd bootstrap` is needed.

**Zero-remote trap:** with NO Dolt remote configured, `bd dolt push` offers to adopt the git origin,
and fails closed non-interactively (`--no-adopt` / `BD_NO_REMOTE_ADOPT=1` disables it). When swapping remotes, never leave
zero-remote as a resting state: always chain the change in one command:
`bd dolt remote remove origin && bd dolt remote add origin <url>`.

**Verify after swapping remotes:** `bd dolt remote remove` can leave the old value
commented out in `.beads/config.yaml`, and `bd dolt remote add` doesn't always rewrite
`sync.remote` to match. After swapping, confirm:

```bash
grep "sync.remote" .beads/config.yaml
```

If it still shows the old (or code-repo) URL, fix it directly:

```bash
bd config set sync.remote "git+ssh://git@github.com/<owner>/<project>-beads.git"
```

**`bd serve`:** an HTTP API for automation clients; it refuses embedded mode and needs
server or proxied mode. Skip it unless you run a server. Caveats: no TLS; a token grants the whole surface including
destructive `issues:delete` / `issues:sweep`; `actor` is caller-asserted, not authenticated;
hooks do not fire on HTTP writes; `--allow-non-loopback` requires `--auth-token-file`
(see `bd serve --help`).

## Configuration Validation

After any path, validate:

```bash
# Check config
bd config show 2>/dev/null | head -20

# Verify database name is set
grep "name:" .beads/config.yaml 2>/dev/null

# Verify remote is configured
bd dolt remote list

# Check for config drift
bd config drift 2>/dev/null
```

**`bd backup`:** bare `bd backup` takes no backup: it prints help and exits 0. Configure with
`bd backup init <path-or-dolthub-url>`, then `bd backup sync`. Embedded auto-backup is on when a
git remote exists. A `bd backup sync` that fails after upgrading means the backup is in
the manifest-ahead state, which upgrading does not repair: re-seed it.

## Red Flags

**Never:**
- Run `bd init --force` (deprecated): use `--reinit-local` or `--discard-remote` instead
- Manually delete files inside `.dolt/` directories: causes unrecoverable corruption
- Run raw `dolt` CLI commands while bd Dolt server is running: causes journal corruption
- Assume "database not found" means data is missing: it may be a server connectivity issue

**Always:**
- Run diagnostics before taking action
- Export (`bd export --all`) before `--reinit-local`, `--discard-remote` or any recovery that removes `.beads/`; if the export fails, copy `.beads/` into `~/.beads-recovery/` first
- Use `bd dolt ...` commands instead of raw `dolt` commands
- Distinguish "database missing" from "server can't connect" (check `bd dolt status`)
- Commit before pulling: `bd dolt commit` before `bd dolt pull`
- After any pull: repair denormalized blocked flags with `bd recompute-blocked`

## Lessons Learnt (Field-Validated)

### GitHub Push Protection blocks `bd dolt push --force`

**Scenario:** Path C fails on diverged history, and GitHub Push Protection then blocks `bd dolt push --force`, because the Dolt commit history holds a GitHub token (from an earlier `bd config set github.token`).

**Resolution:** Do NOT try to unblock the secret via GitHub's URL. Use Path F to create clean history without the token.

**Prevention:** Use the `GITHUB_TOKEN` env var instead of `bd config set github.token`: env vars are not saved in Dolt commit history.

### `bd init --force` after previous init creates diverged history

**Scenario:** Machine A pushed beads. Machine B runs `bd init --force` (or `bd init` on a fresh clone without bootstrapping), creating an independent Dolt history. Machine B's `bd dolt push` then fails with "no common ancestor".

**Resolution:** On cloned repos, always use `bd bootstrap` (not `bd init`). If divergence already happened, use Path C or Path F. If you need to reinitialize, export first (**Export first, always.** above), then use `bd init --reinit-local` or `bd init --discard-remote`. Never use `bd init --force`.

### Auto-export warning is benign when `issues.jsonl` is gitignored

**Scenario:** Every `bd` write command shows `Warning: auto-export: git add failed: exit status 1`, because bd exports to `issues.jsonl` and tries to `git add` it, but the file is gitignored.

**Resolution:** No action needed. The export file is written; only the `git add` step fails.

**Capture what you learned.** At close, save proven insights that hold next month. Never save guesses, one-offs, or secrets (tokens, keys, PII: every later session reads them). No word such as token or key in the name: the start hides it. Name taken? Nothing is saved: pick another, or merge every fact and run only the second command. Ask before dropping one.

```bash
bd recall <kind>-<what-it-says> || # lesson, root-cause, pattern, correction, preference
{ bd remember --key <kind>-<what-it-says> -- "$(cat)"; } <<'LESSON'
<insight, no LESSON line>
LESSON
```

## Integration

**Called by:**
- SessionStart hook, when beads context injection fails (or a manual `bd prime` fails)
- Any workflow where `bd` commands return database errors

**Pairs with:**
- **using-superpowers**: beads quick reference for post-init commands
- **finishing-a-development-branch**: pushes tasks (`bd dolt push`) only after a yes, and only if a remote exists
