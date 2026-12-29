---
sidebar:
  order: 1
description: What your agent remembers between sessions, what it loads by itself, what it has to look up, and what never to store.
---

# How the memory works

Your agent forgets everything when a session ends. The plugin keeps what matters in a database in your project, and gives it to the next session.

![A session saves a lesson to the memories. The next session opens with their names, and with the full text of those that fit. It looks up the notes. When many pile up, the tidy-up merges and sorts them after you approve, and moves findings, designs and decisions to the notes](../assets/understand/memory.svg)

## Three things are kept

| What | Example | How the next session gets it |
|---|---|---|
| Tasks | "Add the `--json` flag", half done | The agent asks for the list |
| Memories (B) | "The staging config lives in `config/staging.yaml`" | They load by themselves: in full, or by name |
| Notes (E) | Why you chose one queue over another | The agent searches for them |

A memory is a rule to follow without being asked. A note is something to read when the subject comes up.

## What loads by itself

Your memories open each session (2). There is nothing to set up or to tidy first.

- The last handoff comes first: in full, or by name if it is over 2,000 bytes. Older handoffs come by name only.
- Then comes the name of each memory, as many as fit.
- While there is room, a memory comes in full. In a new project, that is usually all of them.

The agent reads the full text of a memory when its name fits the task. So the name matters: `staging-config-lives-in-config-folder` says more than `note-3`.

Cursor, GitHub Copilot CLI and Hermes Agent have less room, so they show fewer. Some agents load no memories at the start: see [the list](../architecture/session-start.md#how-each-agent-gets-its-text).

## How a lesson gets in

- The agent saves one when it finishes a piece of work, such as the cause of a bug.
- You can ask at any time: "remember that the staging config lives in `config/staging.yaml`".
- `session-handoff` saves the address of the handoff that it writes.

## How it stays small

After a session with several new memories, the agent offers a tidy-up (D). It merges repeats, and moves findings and decisions to the notes. It shows you each change first, and waits for your yes.

Claude Code, Qwen Code, Muse and OpenCode also offer it when the names no longer all fit. Cursor, GitHub Copilot CLI and Hermes Agent do not, as they have less room. A start hook that you added by hand does not either. You can ask for a tidy-up at any time.

## An example

```text
$ bd remember --key staging-config "The staging config lives in config/staging.yaml"
$ bd memories staging
Memories matching "staging":

  staging-config
    The staging config lives in config/staging.yaml
```

To remove it: `bd forget staging-config`.

To search the titles of your notes: `bd search "queue" --status all`.

## Good to know

- **Never store a password or a key.** `bd forget` removes a memory from the list, and its history still holds it.
- A memory that may hold a password or a key opens a session by name only. The agent must ask you before it reads it.
- Everything stays on your machine until you [share the database](../guides/share-one-database.md).
- Without bd, the skills still work. Each session then starts with no memory.

## Where next

- [Inside session start](../architecture/session-start.md): how the memories are picked
- [Memories are missing](../reference/problems-and-fixes.md#c-tasks-or-memories-are-missing)
