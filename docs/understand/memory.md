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

The agent reads the full text of a memory when its name fits the task. So the name matters: `lesson-staging-config-is-in-config-folder` says more than `note-3`.

Cursor, GitHub Copilot CLI and Hermes Agent have less room, so they show fewer. Some agents load no memories at the start: see [the list](../architecture/session-start.md#how-each-agent-gets-its-text).

## How a lesson gets in

- The agent saves one when it finishes a piece of work, such as the cause of a bug.
- You can ask at any time: "remember that the staging config lives in `config/staging.yaml`".
- `session-handoff` saves the address of the handoff that it writes. The name holds the date and the time.

Each lesson has a name that says it, such as `lesson-run-database-tests-one-at-a-time`. The first word is the kind: `lesson`, `root-cause`, `pattern`, `correction` or `preference`. The name holds no word such as "token" or "key", as the start of a session can hide such a memory.

Before the agent saves a lesson, it looks up the name:

- **The name is free.** The lesson is saved whole. A command that it quotes is kept as text, and does not run.
- **The name is taken.** Nothing is saved, and the agent reads the lesson that holds the name. It then picks another name, or merges the two. It asks you before it drops a fact.

## How it stays small

When the names no longer all fit, the agent offers a tidy-up (D) at the start of a session. You can also ask for one at any time: "clean up memories".

The tidy-up merges repeats, gives a clear name to a memory whose name is unclear, and moves findings and decisions to the notes. It shows you each change first, and waits for your yes.

Claude Code, Qwen Code, Muse and OpenCode make the offer. Cursor, GitHub Copilot CLI and Hermes Agent do not, as they have less room. A start hook that you added by hand does not either.

`getting-up-to-speed` tells you when a lesson is out of date. It removes the lesson only after your yes.

## An example

```text
$ bd recall lesson-staging-config-is-in-config-folder
No memory with key "lesson-staging-config-is-in-config-folder"
$ bd remember --key lesson-staging-config-is-in-config-folder "The staging config lives in config/staging.yaml"
$ bd memories staging
Memories matching "staging":

  lesson-staging-config-is-in-config-folder
    The staging config lives in config/staging.yaml
```

The first command shows that the name is free. If you save under a name that is taken, `bd` replaces the memory that holds it.

To remove it: `bd forget lesson-staging-config-is-in-config-folder`.

To search the titles of your notes: `bd search "queue" --status all`.

## Good to know

- **Never store a password or a key.** `bd forget` removes a memory from the list, and its history still holds it.
- A memory that may hold a password or a key opens a session by name only. The agent must ask you before it reads it. The plugin checks the name and the text together, and hides too much rather than too little.
- If the name itself may hold a password or a key, the name is not shown either. The memory is only counted.
- Everything stays on your machine until you [share the database](../guides/share-one-database.md).
- Without bd, the skills still work. Each session then starts with no memory.

## Where next

- [Inside session start](../architecture/session-start.md): how the memories are picked
- [Memories are missing](../reference/problems-and-fixes.md#c-tasks-or-memories-are-missing)
