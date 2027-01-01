---
sidebar:
  order: 1
description: Every skill in beads-superpowers, what starts it, what you get, and where it waits for you.
---

# Skills

A skill is a set of steps that your agent follows for one kind of work. Find yours below, by what you want to do.

![Design skills pass a design to the plan and build skills, which pass code to the check and finish skills, which pass lessons to the remember skills. The fix skills pass the cause of a problem to the build skills. You start three skills yourself](../assets/reference/skills.svg)

## How a skill starts

- By itself: before each piece of work, the agent looks for a skill that fits.
- By its name: on Claude Code, type `/beads-superpowers:stress-test`. On another agent, ask for the skill by name.
- Not at all: say "skip brainstorming", and the agent does. It never skips a security check.

If you installed with `npx`, the names have no `beads-superpowers:` in front.

`using-superpowers` is not in the tables. It opens each session, and tells the agent to use the rest.

## A. Design

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `brainstorming` | You ask for something new, or a change, in software or not | An agreed design. For larger work, a spec file | At the design, and at the spec |
| `stress-test` | You pick it at the spec or the plan, or say "poke holes in this" | A stronger document, with each decision written down | At each point |
| `research-driven-development` | You ask "what is X", or "compare A and B" | A file of findings with sources | No |

## B. Plan and build

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `writing-plans` | You approve a spec | A plan file, with a test for each task | At the plan, then for who builds |
| `subagent-driven-development` | You choose many agents | Each task built by one agent and reviewed by another | When only you can decide |
| `executing-plans` | You choose this session | Every task built here, then one review | When only you can decide |
| `test-driven-development` | Code is about to change | A test that failed first, then the code | No |
| `dispatching-parallel-agents` | Two or more tasks do not depend on each other | Several agents at work at once | No |
| `using-git-worktrees` | Work needs its own space | A second folder on its own branch | Before it makes one that you asked for |

## C. Check and finish

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `requesting-code-review` | A task or a feature is built | Problems, sorted by how serious they are | No |
| `receiving-code-review` | Review comments arrive | Each comment checked against the code, then a fix or a reason | When a comment is unclear |
| `verification-before-completion` | The agent is about to say "done" | The command that proves it, and its output | No |
| `document-release` | The code is ready to merge | Docs that match the change | Before a larger rewrite, or a new version number |
| `finishing-a-development-branch` | The work is proven, or the session ends | A merge, a pull request, or a branch kept for later | For which of the three, or before a push when the session ends |

## D. Fix

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `systematic-debugging` | A test, a build or the program fails | The root cause, then the fix | When three fixes have failed |
| `diagnosing-superpowers` | You ask why a session went badly | [A report, with proof](../guides/find-what-went-wrong.md) | For what you expected, and before anything is sent |

## E. Remember

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `memory-curator` | Names no longer all fit and you say yes, or you say "clean up memories" | Fewer, clearer memories | Before it changes any |
| `project-init` | The task database is missing or broken | A database that works, and a backup | Before a step that you cannot undo |

## F. Start yourself

| Skill | Run it when | What you get |
|---|---|---|
| `getting-up-to-speed` | Each session starts | Where the project stands. It then waits for you to pick the work |
| `session-handoff` | You stop with work unfinished | A file that the next session reads |
| `bd-worktree` | You want a second session on the same project | A second folder that shares your tasks |

## See the task commands

`bd human` lists the commands for your tasks, for the version of bd that you have.
