---
sidebar:
  order: 2
description: Take a feature from an idea to a merged change, with the five points where the agent waits for you.
---

# Build a feature

Use this for a new project, a new part of a system, or a change that touches many parts. The agent stops for you five times.

![You say what you want. You agree the design, read the spec, read the plan and choose who builds. The agent builds each task with a failing test first, a fresh agent reviews the whole change, and you choose how to finish](../../assets/guides/build-a-feature.svg)

1. Start a session, and run `getting-up-to-speed`.
2. Say what you want, who it is for, and why.
3. Agree the design (B). Answer one question at a time, pick one of two or three approaches, and approve each part.
4. Read the spec (C), the file that says what will be built. A second agent has read it first, to find gaps.
5. Read the plan (D), the list of small tasks.
6. Choose who builds (E). The agent recommends one.
7. Let it run (F, G). It does not ask "shall I continue?".
8. Choose how to finish (H): merge, open a pull request, or keep the branch.

Each yes covers only what you just read.

## Test the idea first

At the spec and at the plan, you can pick "Approved + stress-test". The agent then challenges the document, one point at a time.

## Choose who builds

| | Many agents | This session |
|---|---|---|
| Its name in the chat | Subagent-Driven | Inline Execution |
| Pick it for | More than about eight tasks, or work on logins, secrets, permissions or deletion | Shorter plans |
| Who reviews | A fresh agent after each task, then one for the whole change | One fresh agent at the end |
| Cost | Higher | Lower |

## When it stops early

The agent stops for a question that the spec does not settle, a security risk, or a step that cannot be undone.

If the session ends halfway, start a new one, run `getting-up-to-speed`, and ask it to continue the plan. Finished tasks stay finished.

## Check it worked

The agent shows you the test results, and each decision that it made for you. Read them before you merge.

## Undo it

- Before the merge: ask the agent to discard the work, then type `discard`.
- After the merge: ask it to revert the change.
