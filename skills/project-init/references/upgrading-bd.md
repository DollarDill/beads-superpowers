# project-init: Upgrading bd to 1.4.0

The bright lines in `SKILL.md` hold throughout: the schema migration is the user's decision, the user
types the migrate command themselves, and v1.2.0/v1.2.1 are never installed. Upstream notes: <https://github.com/gastownhall/beads/releases/tag/v1.4.0>.

## Before installing

- **Gas City first:** if `gc` is on PATH, run `command gc version` (`gc` is also a common shell
  alias and a Graphviz tool; if the output does not name Gas City, ask the user whether they use Gas City).
  Gas City older than 1.5.2: stop; the user upgrades gc to 1.5.2 by gc's own guide
  before bd 1.4.0 (gc 1.5.1 and older cannot use a store bd 1.4.0 migrated; some gc builds migrate
  on `gc start`). See the Gas City section of the upstream release notes (link above).
- **Back up** with the bd you have now:
  `install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-upgrade.jsonl ]; then mv -f ~/.beads-recovery/pre-upgrade.jsonl ~/.beads-recovery/pre-upgrade-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-upgrade.jsonl`
  (plain `bd export` drops memories). After 1.4.0 is installed, `bd export` and `bd backup` refuse
  an unmigrated store; the fallback is a raw copy of `.beads/` into `~/.beads-recovery/` while
  nothing writes to it. Keep backups until the user confirms they can go.
- Unset `BD_ALLOW_MIGRATE` and `BD_ALLOW_REMOTE_MIGRATE`; finish `bd dolt push` / `bd dolt pull`.
- **Remote-backed stores:** exactly one clone migrates and runs `bd dolt push`. Before that, every other
  clone runs `bd dolt push` with its old bd, so that no work is lost, and the migrating clone pulls it.
  Upgrade every bd that uses the store together (`which -a bd` finds strays).

  A `bd dolt pull` with the old bd does not prepare a clone: bd 1.4.0 still refuses it, and `bd bootstrap`
  says there is nothing to do. So after the migrated store is pushed, each other clone installs 1.4.0 and
  takes a new copy. It moves its local `.beads/` aside first (a raw copy, since `bd export` refuses an
  unmigrated store):

  ```bash
  install -d -m 700 ~/.beads-recovery
  mv .beads ~/.beads-recovery/"$(basename "$PWD")-old-$(date +%Y%m%d-%H%M%S)"
  git restore .beads     # the committed config, which holds the remote's address
  git pull
  bd bootstrap
  ```

## The migration (the user's command)

Until the store is migrated, 1.4.0 refuses every command, reads included, with "This database is at
schema v66; this bd release uses schema v74" and the command `bd migrate schema`. The text also
offers `BD_ALLOW_MIGRATE=1 bd <command>` for scripted use: an agent never follows it.

- Every refused command first prints a misleading "Smart gate (BD_SMART_GATE): auto-applying ...
  migrations" line. Nothing is applied; repeat runs still refuse.
- Plain `bd migrate --yes` is refused on an unmigrated store (it only updates the version marker on
  a migrated one). `bd migrate --dry-run` reports the version marker only.
- Running `bd migrate schema` is the consent; it does not prompt, and it is one-way. The user types
  it themselves, even after agreeing. The run that migrates can print `Schema already at v74`
  (upstream known issue).
- **Remote-backed store:** the user runs plain `bd migrate schema` first; it succeeds when the
  remote is at the same schema version. If that fails, only if the remote-migrate gate refuses and the user is the
  single designated migrator, the user runs `bd migrate schema --force` (twin of
  `BD_ALLOW_REMOTE_MIGRATE=1`), then `bd dolt push`. The agent never runs either.
- **Gas City 1.5.1 or older:** migrate nothing on a city's or rig's stores; do not hand over
  `bd migrate schema`. If bd 1.4.0 already reached the machine, the agent stops and tells the user:
  the user stops the city (`gc stop`), then upgrades gc to 1.5.2 and follows its guide, or
  goes back to bd 1.3.4 on the still-unmigrated store.

## After (once the user says they have migrated)

Safe and idempotent; propose them and run them with the user's go:

1. Run `bd recompute-blocked` once per workspace (`--json` reports `rows_corrected`): a stale
   `is_blocked` flag can silently hide ready beads from `bd ready`.
2. `bd hooks install`: marker-delimited sections, content outside the markers is preserved.
   Add `--beads` only if hooks already live in `.beads/hooks/` (e.g. `core.hooksPath` points
   there): use the same target your hooks already use.
3. Bare `bd migrate` updates the version marker only; it never migrates an unmigrated store.
4. Re-run any `bd setup` used before and `chmod 600` the settings files it left at 0644.

## Going back

Going back from a 1.4.0 migration means restoring the backup; there is no schema-cursor rollback
for it. Never run a bd 1.3.x against a migrated store.

## Poisoned v1.2.0 / v1.2.1

Running either binary once migrated the local Dolt schema; every other bd then refuses with
`schema version mismatch: database is at v65`. Recover in this order: back up; upgrade
**every** machine and clone to 1.4.0 *first* (a leftover 1.2.1 binary silently re-migrates); then
follow the [upstream runbook](https://beads.gascity.com/recovery/accidental-1-2-1-release).
