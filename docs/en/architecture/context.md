---
sidebar:
  order: 1
description: What beads-superpowers is, and the people and systems around it, in one C4 context diagram.
---

# beads-superpowers and what is around it

Your coding agent does the work. beads-superpowers gives it a method to follow, and Beads gives it a memory that lasts between sessions.

![You ask and approve through your coding agent. The agent loads skills from beads-superpowers, changes your project and tracks work in Beads. beads-superpowers reads memories from Beads, and can show you mockups](../../assets/architecture/context.svg)

| | What it is | What it does here |
|---|---|---|
| A. Developer | You | Asks for work, and approves each stage |
| B. Coding agent | Claude Code, Codex, OpenCode and nine more | Follows the skills, and writes the code |
| C. Your project | A git repository | Holds the code, and the specs and plans that you approve |
| D. beads-superpowers | This plugin | Tells the agent how to design, test, debug and review |
| E. Beads | A task tracker with its own database, used through `bd` | Remembers tasks, decisions and lessons |

- The plugin never writes code by itself. Every change goes through your agent (3).
- The plugin still works without Beads. You lose the memory between sessions.
- Mockups open in your browser, only after you agree to them (6).

Next: [the main parts](containers.md)
