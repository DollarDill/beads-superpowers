---
sidebar:
  order: 6
description: Remove what the old curl installer left on your machine, close its security hole, and move to the plugin.
---

# Leave the old installer

Use this if you ever installed with the `curl` script. Its hook has [a security hole](https://github.com/DollarDill/beads-superpowers/security/advisories/GHSA-4qx7-gc7f-vq99) that no update can reach. You end with the plugin, which has the fix.

![Remove the old hook, list the old skill folders, delete only the ones marked as ours, then install the plugin](../../assets/guides/leave-the-old-installer.svg)

If the script said that it used the plugin system, it left nothing behind. Skip to step 4.

## 1. Remove the old hook

This saves a copy of your settings, then removes only our entries:

<!-- migration-snippet:settings-cleanup -->
```bash
python3 -I - "$HOME/.claude/settings.json" <<'PY'
import json, os, sys, time
path = os.path.realpath(sys.argv[1])
try:
    with open(path, encoding="utf-8") as f:
        raw = f.read()
    data = json.loads(raw)
except FileNotFoundError:
    print("nothing to remove: %s does not exist" % path)
    sys.exit(0)
except (OSError, ValueError) as e:
    print("refusing: %s cannot be read or is not valid JSON (%s); nothing changed" % (path, e), file=sys.stderr)
    sys.exit(1)
ours = {"SessionStart": "beads-superpowers-session-start.sh",
        "UserPromptSubmit": "beads-superpowers-reminder.sh"}
hooks = data.get("hooks") if isinstance(data, dict) else None
removed = 0
if isinstance(hooks, dict):
    for event, needle in ours.items():
        groups = hooks.get(event)
        if not isinstance(groups, list):
            continue
        kept_groups = []
        for group in groups:
            inner = group.get("hooks") if isinstance(group, dict) else None
            if not isinstance(inner, list) or not inner:
                kept_groups.append(group)
                continue
            kept = [h for h in inner if not (isinstance(h, dict) and needle in str(h.get("command", "")))]
            removed += len(inner) - len(kept)
            if kept:
                group["hooks"] = kept
                kept_groups.append(group)
        if kept_groups:
            hooks[event] = kept_groups
        elif groups:
            del hooks[event]
if not removed:
    print("nothing to remove: no beads-superpowers hooks in %s" % path)
    sys.exit(0)
mode = os.stat(path).st_mode & 0o777   # the backup and the new file are never more open than the original
def create_new(name):   # O_EXCL: never reuse or follow an existing file or link
    fd = os.open(name, os.O_WRONLY | os.O_CREAT | os.O_EXCL, mode)
    os.fchmod(fd, mode)   # exactly the original's mode, whatever the umask
    return os.fdopen(fd, "w", encoding="utf-8")
backup = "%s.bak-%s" % (path, time.strftime("%Y%m%d-%H%M%S"))
try:
    f = create_new(backup)
except FileExistsError:
    backup = "%s-%d" % (backup, os.getpid())
    f = create_new(backup)
with f:
    f.write(raw)
tmp = "%s.tmp-beads-superpowers-%d" % (path, os.getpid())
try:
    with create_new(tmp) as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.replace(tmp, path)
except BaseException:
    if os.path.lexists(tmp):
        os.unlink(tmp)
    raise
print("removed %d beads-superpowers hook(s) from %s; backup: %s" % (removed, path, backup))
PY
```
<!-- /migration-snippet:settings-cleanup -->

Then delete the files that the hook ran:

```bash
rm -f ~/.claude/hooks/beads-superpowers-session-start.sh ~/.claude/hooks/beads-superpowers-reminder.sh
rm -rf ~/.claude/hooks/beads-superpowers
```

## 2. List the old skills

Other plugins use the same skill names, so never delete a folder by its name. This command deletes nothing. It tells you which folders are ours:

<!-- migration-snippet:list-ours -->
```bash
found=0
for root in "${BEADS_SUPERPOWERS_SKILLS_DIR:-$HOME/.claude/skills}" "$HOME/.codex/skills" "$HOME/.config/opencode/skills"; do
  for name in auditing-upstream-drift brainstorming dispatching-parallel-agents document-release \
      executing-plans finishing-a-development-branch getting-up-to-speed memory-curator project-init \
      receiving-code-review requesting-code-review research-driven-development session-handoff setup \
      stress-test subagent-driven-development systematic-debugging test-driven-development \
      tracking-with-beads using-git-worktrees using-superpowers verification-before-completion \
      write-documentation writing-plans writing-skills; do
    d="$root/$name"
    { [ -e "$d" ] || [ -L "$d" ]; } || continue
    found=1
    if [ -f "$d/SKILL.md" ] && grep -Eq 'beads-superpowers|\bbd (create|close|ready|prime|show|remember)' "$d/SKILL.md"; then
      if [ -L "$d" ]; then echo "ours (symlink: remove the link only)  $d"; else echo "ours  $d"; fi
    else
      echo "not ours  $d"
    fi
  done
done
[ "$found" = 1 ] || echo "nothing found: no skill folders from the script"
```
<!-- /migration-snippet:list-ours -->

## 3. Delete what is ours

If you now update with `npx`, keep these folders, run `bd setup claude`, and stop here.

| Line | Do this |
|---|---|
| `ours` | Delete the folder |
| `ours (symlink: remove the link only)` | Delete the link, not the folder behind it |
| `not ours` | Leave it |

Then delete these, if you have them:

- `.beads-superpowers-version`, in the same skills folder
- `~/.claude/agents/yegge.md`, if the script added it
- For OpenCode, `beads-superpowers-plugin.ts` in `~/.config/opencode/plugins/`, and `session-start` in `~/.config/opencode/hooks/`

## 4. Install the plugin

[Add the plugin for your agent](../../../INSTALL.md#2-add-the-plugin), then start a new session.

## Check it worked

Run the commands in steps 1 and 2 again. The first says "nothing to remove". The second shows no line that starts with `ours`.

## Undo it

The first command prints the path of its backup. Copy that file over `~/.claude/settings.json`. This brings the security hole back.
