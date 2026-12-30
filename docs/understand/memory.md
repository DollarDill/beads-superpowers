---
sidebar:
  order: 1
description: What your agent remembers between sessions, what it loads by itself, what it has to look up, and what never to store.
---

# How the memory works

Your agent forgets everything when a session ends. The plugin keeps what matters in a database in your project, and gives the next session a small part of it.

![A session saves a lesson to the memories. The next session opens with the few that fit, and looks up the rest. When many pile up, the tidy-up merges and sorts them after you approve, and moves findings, designs and decisions to the notes](../assets/understand/memory.svg)

## Three things are kept

| What | Example | How the next session gets it |
|---|---|---|
| Tasks | "Add the `--json` flag", half done | The agent asks for the list |
| Memories (B) | "The staging config lives in `config/staging.yaml`" | The most important load by themselves |
| Notes (E) | Why you chose one queue over another | The agent searches for them |

A memory is a rule to follow without being asked. A note is something to read when the subject comes up.

## What loads by itself

Only a few memories open each session (2). The last handoff comes first, then the memories marked important, until the space is full.

A filter reads each one first. If a memory may hold a password or a key, the session gets its name only, and the agent asks you before it reads it. The filter can miss one, and it hides some harmless ones.

That is on purpose. This project had 202 memories on 2026-12-27, about 156,000 characters. A session opened with two of them.

`getting-up-to-speed` shows the agent one line for each of the others that matter. Some agents load no memories at the start: see [the list](../architecture/session-start.md#how-each-agent-gets-its-text).

## How a lesson gets in

- The agent saves one when it finishes a piece of work, such as the cause of a bug.
- You can ask at any time: "remember that the staging config lives in `config/staging.yaml`".
- `session-handoff` saves the address of the handoff that it writes.

## How it stays small

After a session with several new memories, the agent offers a tidy-up (D). It merges repeats, marks what is important, and moves findings and decisions to the notes. It shows you each change first, and waits for your yes.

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
- Everything stays on your machine until you [share the database](../guides/share-one-database.md).
- Without bd, the skills still work. Each session then starts with no memory.

## Where next

- [Settings](../reference/settings.md): when the agent offers a tidy-up
- [Memories are missing](../reference/problems-and-fixes.md#c-tasks-or-memories-are-missing)
