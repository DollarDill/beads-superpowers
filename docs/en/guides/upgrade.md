---
sidebar:
  order: 4
description: Move from an older bd to 1.4.0 or newer without losing your tasks, on one machine or several.
---

# Upgrade the task database

Use this when you have bd 1.3 or older, or when you see "bd refuses this project's database". You end with bd 1.4.0 or newer, and all of your tasks.

![Back up with the old bd, install the new bd, change the database, then check it. If you share the database, your other machines take a new copy. If it fails, go back with the old bd and the backup](../../assets/guides/upgrade.svg)

> [!WARNING]
> The change is one-way. Only a backup takes you back.

If you use Gas City, stop here and follow [its steps](https://github.com/gastownhall/beads/releases/tag/v1.4.0) first. An older Gas City cannot use the new database.

## On one machine

1. Close every agent session.
2. If you share the database, run `bd dolt push` on each machine, then `bd dolt pull` on this one.
3. In each project, back up with the bd that you have now:

   ```bash
   B=~/.beads-recovery/$(basename "$PWD")-$(date +%Y%m%d-%H%M%S)
   install -d -m 700 ~/.beads-recovery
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

On each other machine, install the new bd. Then take a new copy in each project:

```bash
install -d -m 700 ~/.beads-recovery
mv .beads ~/.beads-recovery/$(basename "$PWD")-old-$(date +%Y%m%d-%H%M%S)
git restore .beads
git pull
bd bootstrap
```

This needs the setup from [share one database](share-one-database.md).

## Check it worked

```bash
bd version     # 1.4.0 or newer
bd list        # your tasks
bd memories    # your lessons
```

`bd migrate schema` can say "Schema already at v74" when it has just made the change. That is normal.

## Undo it

You lose the work since the backup, and the old bd has known security holes. If you share the database, go back only before you push the change.

1. If you used Homebrew, run `brew uninstall beads`. Then install the old bd: `npm install -g --allow-scripts=@beads/bd @beads/bd@1.3.4`
2. Find your backup: `ls ~/.beads-recovery`
3. Put it back:

   ```bash
   mv .beads ~/.beads-recovery/$(basename "$PWD")-new
   cp -R ~/.beads-recovery/<your backup> .beads
   ```
