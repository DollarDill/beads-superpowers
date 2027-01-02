---
sidebar:
  order: 4
description: Move to a newer bd without losing your tasks, on one machine or several, and go back if you have to.
---

# Upgrade the task database

Use this when you move to bd 1.4 or 1.5 from an older one, or when you see "bd refuses this project's database". You end with the new bd, and all of your tasks.

![Back up with the old bd, install the new bd, change the database, then check it. If you share the database, your other machines take a new copy. If it fails, go back with the old bd and the backup](../assets/guides/upgrade.svg)

> [!WARNING]
> The change is one-way. Only a backup takes you back.

If you use Gas City, stop here and follow [its steps](https://github.com/gastownhall/beads/releases/tag/v1.5.0) first. An older Gas City cannot use the new database: bd 1.5 needs Gas City 1.6.0.

## On one machine

1. Close every agent session.
2. If you share the database, run `bd dolt push` on each machine, then `bd dolt pull` on this one.
3. In each project, back up with the bd that made the database. If the new bd is installed already, it refuses, so [install the old one](#undo-it) first:

   ```bash
   B=~/.beads-recovery/$(basename "$PWD")-$(date +%Y%m%d-%H%M%S)
   install -d -m 700 ~/.beads-recovery
   bd version | tee "$B.version"       # the bd to go back to
   bd export --all -o "$B.jsonl"
   cp -R .beads "$B"
   ```

4. Install the new bd, with the one line that fits:

   ```bash
   brew upgrade beads                                          # if you used Homebrew
   npm install -g --allow-scripts=@beads/bd @beads/bd@latest    # if you used npm
   ```

5. In each project, change the database. Type this yourself: your agent will not.

   ```bash
   bd migrate schema
   bd recompute-blocked
   bd hooks install
   ```

6. Commit the files that changed in `.beads/`.

## On your other machines

Change the database on one machine only. Then run `bd dolt push` there.

> [!WARNING]
> Does this machine have tasks that it never pushed? The steps below leave them out. On bd 1.4, run `bd dolt pull` with the old bd, then install the new bd, and skip the steps. On an older bd, stop: keep `.beads` as it is, and [ask for help](../../SUPPORT.md).

On each other machine, install the new bd. Then take a new copy in each project:

```bash
install -d -m 700 ~/.beads-recovery
mv .beads ~/.beads-recovery/$(basename "$PWD")-old-$(date +%Y%m%d-%H%M%S)
git restore .beads
git pull
bd bootstrap
```

This needs the setup from [share one database](share-one-database.md).

## Make sure that it worked

```bash
bd version     # the new one
bd list        # your tasks
bd memories    # your lessons
```

`bd migrate schema` can say "Schema already at" the new version when it has just made the change. That is normal.

## Undo it

You lose the work since the backup. A bd before 1.4 has known security holes. If you share the database, go back only before you push the change.

1. Find your backup, and the version of bd that made it. An older bd than that cannot open it:

   ```bash
   ls ~/.beads-recovery
   cat ~/.beads-recovery/*.version
   ```

2. Install that version. If you used Homebrew, run `brew uninstall beads` first:

   ```bash
   npm install -g --allow-scripts=@beads/bd @beads/bd@<version>
   ```

3. Put the backup back:

   ```bash
   mv .beads ~/.beads-recovery/$(basename "$PWD")-new
   cp -R ~/.beads-recovery/<your backup> .beads
   ```
