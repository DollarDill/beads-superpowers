---
sidebar:
  order: 4
description: How an approved plan becomes reviewed code, who may change what, and what happens when a task fails.
---

# Inside a plan run

No agent approves its own work. One builds a task, another reviews it, and the session keeps the list.

![The session takes a task from Beads and writes a brief. A builder reads the brief, builds in a separate copy and writes a report. A reviewer reads the report and the diff, and gives the session a verdict. The session asks you what it cannot settle](../../assets/architecture/plan-run.svg)

| Piece | Job | Code |
|---|---|---|
| B1. The session | Hands out tasks, runs all of the tests, and alone writes to Beads | [`SKILL.md`](https://github.com/DollarDill/beads-superpowers/blob/main/skills/subagent-driven-development/SKILL.md) |
| B2. Builder | Writes a failing test, then the code, then a report | [`implementer-prompt.md`](https://github.com/DollarDill/beads-superpowers/blob/main/skills/subagent-driven-development/implementer-prompt.md) |
| B3. Reviewer | Says whether the task meets the spec, and whether the code is good | [`task-reviewer-prompt.md`](https://github.com/DollarDill/beads-superpowers/blob/main/skills/subagent-driven-development/task-reviewer-prompt.md) |
| D4a. Task files | Carry the work between agents, in `.internal/sdd/` | [`scripts/`](https://github.com/DollarDill/beads-superpowers/tree/main/skills/subagent-driven-development/scripts) |

After the last task, one more reviewer reads the whole change.

## When a task fails

1. A new builder gets the problems that the reviewer found.
2. The reviewer checks only those problems, and the session runs all of the tests.
3. After five rounds, the session stops. It records each open problem, and asks you: fix them, or go back to the first version.

## When tasks run side by side

- Up to five tasks run at once, if none needs another.
- Each gets its own copy and its own branch.
- The session merges those that pass, then runs all of the tests again. One failure does not hold up the rest.

## When one session builds it all

[`executing-plans`](https://github.com/DollarDill/beads-superpowers/blob/main/skills/executing-plans/SKILL.md) has no B2. The session writes the code itself, and one reviewer reads the whole change at the end. You choose between the two [when you approve the plan](../guides/build-a-feature.md#choose-who-builds).

## Why it is built this way

- Each builder starts fresh, so no agent defends its own mistake.
- Work passes in files, so the session does not fill up with other agents' text.
- Progress lives in Beads, so a session that ends halfway can continue.
- The session settles a conflict only when the spec does, and lists each case for you. A security problem always comes to you.

## Change it safely

- Run `just contracts`. It checks the rules that these skills must keep.
- Compare the new text with the old one: `just evalbase <commit> subagent-driven-development`. This costs money.

Up: [the main parts](containers.md)
