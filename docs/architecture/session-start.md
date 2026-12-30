---
sidebar:
  order: 3
description: How beads-superpowers opens a session, what it checks before it runs anything, and how to change it safely.
---

# Inside session start

Session start runs before you type a word, in a project that it cannot trust yet. So it runs no program from your project, and it never stops your session.

![The agent calls the safe launcher, which runs session start. It cleans the path, stops a second run, checks the database, picks the memories that fit, adds the first skill, and returns the opening text](../assets/architecture/session-start.svg)

| Piece | Job |
|---|---|
| D2. Safe launcher | Finds a `bash` outside your project. If there is none, it ends in silence |
| D3a. Path cleaner | Drops each folder inside your project from the list where programs are found |
| D3b. Repeat guard | Stops a second copy of the text when two hooks start at once |
| D3c. Database check | Asks bd for your memories. If bd refuses the database, the text says so, and tells the agent not to change it |
| D3d. Memory picker | Takes the last handoff note first, then memories marked important. A filter names a memory that may hold a password, and quotes the rest |
| D3e. Text builder | Joins the first skill, a short guide to bd and the memories |

D2 is [`hooks/run-hook.cmd`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/run-hook.cmd). All of D3 is one file, [`hooks/session-start`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/session-start), with the filter in [`hooks/memory-text.awk`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/memory-text.awk).

## How each agent gets its text

| Agent | What opens the session |
|---|---|
| Claude Code, GitHub Copilot CLI, Cursor | Its own start hook calls D2 |
| OpenCode, Hermes Agent | A small plugin calls D2, and adds the text to your first message. On Windows it adds a short note instead |
| Pi, Kimi Code, Gemini CLI | They load the first skill directly, without your memories |
| Codex, Devin CLI, Antigravity | Nothing runs. The agent finds the skills, and loads your memories with `bd prime` |
| Factory Droid | It uses the Claude Code setup. Nobody has confirmed that the hook runs |

On Claude Code, it runs again when you resume, clear or compact a session.

## Why it is built this way

- Claude Code moves a hook's text out of sight above 10,000 characters. So D3 stops at 9,500 bytes, and D3d gets what is left after the first skill.
- A project can hold its own `bash` or `bd`. D2 and D3a compare the real folders, so a link or a change of case does not fool them.
- A project can bring its own memories. So each one is quoted, and none can pose as our text. If the filter cannot run, D3d shows no memory.
- An agent can start a hook with an empty path. The first skill still loads then, because that part needs no other program.

## Change it safely

- Run `just hooks` after any change here. For D2, run `just shells` too.
- A longer first skill leaves less room for memories. `tests/hooks/test-bootstrap-budget.sh` fails first.
- The path rule lives in four places: D2, D3, and the OpenCode and Hermes plugins. Change all four together. The Pi extension needs no rule, because it starts no program.

Up: [the main parts](containers.md)
