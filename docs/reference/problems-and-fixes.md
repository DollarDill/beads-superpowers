---
sidebar:
  order: 3
description: The messages and symptoms you can meet with beads-superpowers, what each one means, and how to fix it.
---

# Problems and fixes

Find what you see, then do what the last column says.

![Start from what you see. No skills leads to table B, missing memories to table C, a failed sync to table D, and odd work by the agent to table E](../assets/reference/problems-and-fixes.svg)

## B. It does not load

| You see | It means | Do this |
|---|---|---|
| No skills in the list | The plugin is missing or out of date | [Update it](../../INSTALL.md#update), then start a new session |
| An update changes nothing | Your agent kept the old copy | Remove the plugin, then [install it again](../../INSTALL.md#2-add-the-plugin) |
| Two skills with the same name | [obra/superpowers](https://github.com/obra/superpowers) is installed too | Remove one of the two |
| "beads context is injected twice" | bd has its own start-up hook | [Remove bd's hook](#remove-bds-own-start-hook) |
| The first skill loads twice | The old `curl` installer left a hook | [Remove it](../guides/leave-the-old-installer.md) |
| Skills are there, but none starts by itself, on Windows | There is no Git Bash | Install [Git for Windows](https://gitforwindows.org) |
| "Custom skills in ~/.config/superpowers/skills will not be read" | That folder is from an old Superpowers | Move your skills to `~/.claude/skills`, then delete the folder |
| OpenCode shows nothing | OpenCode could not fetch the plugin, or version 2 reads the setting for version 1 | Follow [the OpenCode steps](https://github.com/DollarDill/beads-superpowers/blob/main/.opencode/INSTALL.md#troubleshooting) |

## C. Tasks or memories are missing

| You see | It means | Do this |
|---|---|---|
| `bd: command not found`, or "beads not found" | bd is not installed | [Install bd](../../INSTALL.md#1-install-bd) |
| "no beads database found" | This project is not set up | [Set it up](#set-up-a-project). On a second machine, [copy the database](../guides/share-one-database.md) instead |
| "bd refuses this project's database" | The database is older than bd | [Upgrade it](../guides/upgrade.md) |
| "database is at v74, binary knows up to v66" | bd is older than the database | Install a newer bd |
| "database is at v65" | bd 1.2.0 or 1.2.1 ran here. Both were released by mistake | Install the newest bd on every machine, then follow [bd's recovery steps](https://beads.gascity.com/recovery/accidental-1-2-1-release) |
| "bd is installed under your home directory" | Your home folder is a git repository, so bd looks like a part of the project | Set `CLAUDE_PROJECT_DIR` to your project's folder |
| No memories, and bd is inside the project | The plugin never runs a program from your project | Install bd outside it |
| No first skill, with Muse | The start hook waits for your approval, or you have not trusted the project | [Approve it](../../INSTALL.md#muse), and trust the project |
| No memories, with OpenCode or Hermes on Windows | They cannot load them there | Ask the agent to load your beads context |
| "The memories could not be read" | bd is installed, and gave an error | [Ask bd yourself](#see-why-bd-cannot-read-your-memories) to see the error |
| Fewer memories than you expect, and you added a start hook by hand | Your hook puts the memories after the first skill, where there is less room | Remove your own hook. The plugin has its own |
| A memory comes by name, with "May hold a credential" | Its text has a word such as "token" or "password", or is very long. Or its name ends in a word such as "key" or "auth" | Nothing, if it holds no secret. The agent asks you before it reads it |
| "whose name may hold a credential", "whose name is long or not plain", or "The newest handoff is not shown" | A name with a word such as "token" or "api-key" is never shown, even if it holds no secret. Nor is a name over 200 characters, or one with a space or a sign | [Give the memory another name](#give-a-memory-another-name) |
| No memories after an update, with Muse | Muse turns the start hooks off when an update changes them | [Approve them again](../../INSTALL.md#update) |
| A task that is ready does not show | Its "blocked" mark is out of date | [Work it out again](#work-out-which-tasks-are-blocked) |
| A new file, `.beads/PRIME.md` | The plugin keeps bd's own text short | Nothing. You can [switch it off](settings.md#project-settings) |

Never fix a database with `bd init --force`. It can delete your tasks.

## D. Tasks do not sync

| You see | It means | Do this |
|---|---|---|
| "No remote is configured" | Your tasks stay on this machine | Nothing, or [share the database](../guides/share-one-database.md) |
| "git remote has no branches" | The new repository is empty | Add a first commit to it, such as a README |
| "this URL matches the git origin" | That is your code repository | Use a separate, private one |
| "no common ancestor" | Two machines each started their own database | Ask the agent to use `project-init` |
| "Push cannot contain secrets" | A password or a key is in the history of your tasks | Replace that password or key. Then ask the agent to use `project-init` |

## E. The agent acts oddly

| You see | It means | Do this |
|---|---|---|
| A skill does not start | The agent did not match your words to it | [Ask for it by name](skills.md#how-a-skill-starts) |
| A design for a tiny change | It saw more than a typo | Say "skip brainstorming" |
| It will not skip security | This is on purpose | Let it finish. It is short when there is nothing to find |
| "verification blocked" | It cannot run commands | Run the command that it gives you, and paste the result |
| It stops, and lists open problems | Five rounds of fixes did not settle a task | Decide each one: fix it, or accept it |
| It will not remove a folder in `.worktrees/` | Files there exist nowhere else | Pick: commit, move or delete them |
| The mockup page does not open | It stops after four hours without use | Ask the agent to start it again |
| A session was slow, costly or wrong | Many things can cause this | [Find what went wrong](../guides/find-what-went-wrong.md) |

## The commands

### Remove bd's own start hook

On Claude Code:

```bash
bd setup claude --remove
bd setup claude --remove --global   # if the text still comes twice
```

On Cursor, open `.cursor/hooks.json`, in your project or your home folder. Delete the lines that name `bd cursor-hook`.

### Set up a project

```bash
bd init --skip-agents
```

### See why bd cannot read your memories

In your project:

```bash
bd memories
```

### Give a memory another name

Find its name in your terminal, and read its text:

```bash
bd memories
bd recall "<old name>"
```

Save the text under a short name of letters, digits and hyphens. Then remove the old one:

```bash
bd remember "<the text>" --key <new-name>
bd forget "<old name>"
```

If the old name or text holds a real password or key, replace that password or key too. The history of the database still holds it.

### Work out which tasks are blocked

```bash
bd recompute-blocked
```

## Still stuck

Search [the issues](https://github.com/DollarDill/beads-superpowers/issues), or open a new one. Add your agent, your system, and the output of `bd version`.

For a security problem, follow [SECURITY.md](../../SECURITY.md). Do not open an issue.
