---
sidebar:
  order: 3
description: How beads-superpowers opens a session with the first skill and your memories, what it checks first, and how to change it safely.
---

# Inside session start

Session start runs before you type a word, in a project that it cannot trust yet. So it runs no program from your project, and it never stops your session.

![The agent calls the safe launcher, which runs session start. It cleans the path, stops a second run, checks the database, picks the memories that fit, adds the first skill, and returns one opening text, or two](../assets/architecture/session-start.svg)

| Piece | Job |
|---|---|
| D2. Safe launcher | Finds a `bash` outside your project. If there is none, it ends in silence |
| D3a. Path cleaner | Drops each folder inside your project from the list where programs are found |
| D3b. Repeat guard | Stops a second copy of a text when the same hook is set up twice |
| D3c. Database check | Asks bd for your memories. If bd fails, the text says so. If bd refuses the database, the text also tells the agent not to change it |
| D3d. Memory picker | Takes the last handoff first, then the name of every memory that fits, then full texts while there is room |
| D3e. Text builder | Puts the first skill and a short guide to bd in one text. The memories get a second text, where the agent takes two |

D2 is [`hooks/run-hook.cmd`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/run-hook.cmd), with its macOS and Linux half in [`hooks/run-hook-unix.sh`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/run-hook-unix.sh). D3 is [`hooks/session-start`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/session-start). It runs D3d, which is [`hooks/memory-text.awk`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/memory-text.awk).

## Two texts, where the agent takes two

The first skill fills most of one text. So Claude Code, Qwen Code and Muse start D3 twice, at the same moment:

- `--memories-follow` gives the first text: the first skill and the guide to bd.
- `--memories` gives the second text: the memories, and nothing else.

| Agent | Where your memories arrive | Room for them |
|---|---|---|
| Claude Code, Qwen Code, Muse | In a second text | 9,000 bytes |
| OpenCode | In the one text, after the first skill | 9,000 bytes |
| Cursor, GitHub Copilot CLI, Hermes Agent | In the one text, after the first skill | What the first skill leaves, about 1,500 bytes |

If a name does not fit in 9,000 bytes, the text tells the agent to offer you a tidy. The smaller space gives no such advice. A start hook that you added by hand has the smaller space too.

The agent can put the second text before the first one. Each text makes sense by itself.

Not tested: two texts in Cursor and in Copilot, so they get one. Nobody has run the second text on Windows yet.

## What D3d never shows

- **The text of a memory that may hold a credential.** The agent sees its name, and hears that it must ask you before it reads it. The filter reads the name and the text together, so a word such as "key" or "auth" in the name can hide the text. It hides too much rather than too little, so a memory about a "token" can be hidden too.
- **A name that may hold a credential,** or that has anything but letters, digits, dots, hyphens and underscores. Such a memory is only counted. An agent types names into a terminal, and a name can be a shell command. If it is the newest handoff, one line says that it is not shown, and no older handoff takes its place.
- **A memory that is out of date.** It starts with `[superseded`, and is only counted.

A project from a stranger can bring its own memories. So each line of a memory is quoted, its tags are made harmless, and the text says that your instructions win. Bad advice in plain words can still arrive.

## How each agent gets its text

| Agent | What opens the session |
|---|---|
| Claude Code, Qwen Code, Muse | Two start hooks call D2, one for each text |
| GitHub Copilot CLI | Both start hooks call D2. The first text holds your memories, and the second hook gives nothing |
| Cursor | One start hook calls D2 |
| OpenCode, Hermes Agent | A small plugin calls D2, and adds the text to your first message. On Windows it adds a short note instead |
| Pi, Kimi Code, Gemini CLI | They load the first skill directly. It tells the agent to load your memories itself, if they are not there yet |
| Codex, Devin CLI, Antigravity, Grok Build | Nothing runs. The agent finds the skills, then loads your memories itself |
| Factory Droid | It uses the Claude Code setup. Nobody has confirmed that the hook runs |

OpenCode 2 runs as a service that can hold several projects. So its plugin calls D2 once for each session, in that session's own project. A helper agent gets no opening text, as that text is for the agent that leads.

On Claude Code, it runs again when you resume, clear or compact a session.

## Why it is built this way

- Claude Code moves a hook's text out of sight above 10,000 characters. So each text of a start hook stops at 9,500 bytes.
- Hermes Agent before v1.1.0 cuts a text above 10,000 characters to its two ends, and the first skill is lost. So its one text stops at 9,500 bytes too.
- An agent acts on a name. So D3d places names before full texts, and one long memory never pushes out the others.
- Two hooks at once wait for each other to read the database. So each one reads it once.
- A project can hold its own `bash` or `bd`. D2 and D3a compare the real folders, so a link or a change of case does not fool them.
- An agent can start a hook with an empty path. The first skill still loads then, because that part needs no other program.

## Change it safely

- Run `just hooks` after any change here, then `just agents`. For D2, run `just shells` too.
- A longer first skill leaves less room for memories in Cursor, Copilot and Hermes. `tests/hooks/test-bootstrap-budget.sh` fails first.
- D3d must hide every credential that the script of `getting-up-to-speed` hides. Change both together.
- The path rule lives in four places: D2, D3, and the OpenCode and Hermes plugins. Change all four together. The Pi extension needs no rule, because it starts no program.

Up: [the main parts](containers.md)
