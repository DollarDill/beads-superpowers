---
sidebar:
  order: 2
description: The five parts of beads-superpowers, what each one does, and how a session starts, in one C4 container diagram.
---

# The main parts of beads-superpowers

The skills are plain text, and they hold the method. The other parts exist to put the right text in front of your agent, safely.

![The agent finds the plugin through an adapter. The adapter calls the safe launcher, which runs session start. Session start reads the first skill and your memories, and returns the opening text. The agent then loads skills, starts the browser companion and tracks work in Beads](../assets/architecture/containers.svg)

| Part | Job | Built with | Code |
|---|---|---|---|
| D1. Agent adapters | Tell each agent where the skills are, and when to start | JSON, YAML, JavaScript, Python, TypeScript | One folder for each agent, such as [`.claude-plugin`](https://github.com/DollarDill/beads-superpowers/blob/main/.claude-plugin/plugin.json) |
| D2. Safe launcher | Finds a `bash` that your project cannot replace | Batch and shell script | [`hooks/run-hook.cmd`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/run-hook.cmd), [`hooks/run-hook-unix.sh`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/run-hook-unix.sh) |
| D3. Session start | Builds the opening text: the first skill and your memories | Bash and awk | [`hooks/session-start`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/session-start), [`hooks/memory-text.awk`](https://github.com/DollarDill/beads-superpowers/blob/main/hooks/memory-text.awk) |
| D4. Skills | Hold the method, one skill for each kind of work | Markdown | [`skills/`](https://github.com/DollarDill/beads-superpowers/tree/main/skills) |
| D5. Browser companion | Shows mockups while you design | Node.js | [`skills/brainstorming/scripts/`](https://github.com/DollarDill/beads-superpowers/tree/main/skills/brainstorming/scripts) |

## What happens, in order

1. Your agent finds the plugin through its adapter (2).
2. The adapter calls the launcher, which runs session start (3, 4).
3. Session start reads the first skill, and your memories from Beads (5, 6).
4. The opening text goes back to the agent, before your first message is answered (8). Some agents get the memories as [a text of their own](session-start.md#two-texts-where-the-agent-takes-two).
5. The agent loads a skill when the work calls for it, and tracks the work in Beads (7, 10).

## Good to know

- Claude Code installs only these parts, from a branch named `dist`. The tests and docs stay in the repository.
- Not every agent runs session start. Codex, Devin and Antigravity find the skills by themselves. Pi, Kimi Code and Gemini CLI load the first skill directly.
- On Windows, OpenCode and Hermes start with a short note in place of the opening text.
- D2 is a security boundary. It refuses a `bash` that sits inside the project you opened.
- D5 runs on your own machine, and stops after four hours without use.

Next: [inside session start](session-start.md), or [inside a plan run](plan-run.md)

Up: [what is around it](context.md)
