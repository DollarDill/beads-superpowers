---
sidebar:
  order: 2
description: What you can change in beads-superpowers, where each setting lives, and every file that it writes.
---

# Settings

You can use beads-superpowers without changing a setting. This page lists what you can change, and where.

![What you say in the chat applies to this request and wins. Your instruction file applies to every session, project settings to this project, and shell variables to this machine](../assets/reference/settings.svg)

## Your own rules

Tell the agent once in the chat, or write it in your instruction file to make it last. That is `CLAUDE.md` for Claude Code, and `AGENTS.md` for most other agents. Your rules win over the skills.

| You want | Write this |
|---|---|
| Plans in another folder | Save specs and plans in `docs/plans/` |
| To push by yourself | Do not push. I do that |
| No test first for some code | Skip test-driven-development for files in `scripts/` |

You cannot switch off the security checks. The agent does them even when you ask it to skip them.

## Project settings

These live in `.beads/config.yaml`. To set one:

```bash
bd config set <name> <value>
```

| Name | Default | What it does |
|---|---|---|
| `custom.prime-safety-net` | On | Keeps `bd prime` short, by adding `.beads/PRIME.md`. Set it to `false` to stop that |
| `prime.max-memories` | 1, set by the plugin | How many memories `bd prime` prints. `0` means all |
| `agent.profile` | `conservative` | What `bd prime` tells an agent about commits and pushes. `team-maintainer` lets it push |

To get the full `bd prime` text back:

```bash
bd config set custom.prime-safety-net false
bd config unset prime.max-memories
rm .beads/PRIME.md
```

## Shell variables

Set these before your agent starts.

| Name | Default | What it does |
|---|---|---|
| `VISUAL`, or `EDITOR` | None | The editor that opens a spec or a plan for you |
| `CLAUDE_PROJECT_DIR` | Set by Claude Code | Where your project is. Set it if [your home folder is a git repository](problems-and-fixes.md#c-tasks-or-memories-are-missing) |
| `BSP_MEM_NUDGE_AT` | 150 | How many memories you can have before the agent hears that they need a tidy |
| `BSP_MEM_ESCALATE_AT` | 300 | How many before the agent adds a task to tidy them |

## Agent settings

| Agent | Setting | What it does |
|---|---|---|
| OpenCode | Add `#v<version>` to the end of the line in `opencode.json` | Stays on one version. Pick the [latest release](https://github.com/DollarDill/beads-superpowers/releases/latest): older ones have known security holes, and you then get no fix by itself |
| Codex | `default_subagent_model`, under `[agents]` in `~/.codex/config.toml` | Picks the model for helper agents, so that they do not all use your most expensive one |
| Claude Code | Copy [`yegge.md`](https://github.com/DollarDill/beads-superpowers/blob/main/example-workflow/agents/yegge.md) into `~/.claude/agents/` | Adds an optional lead agent that sorts each request |

bd counts which of its commands you run, without your tasks or your name. `bd metrics off` stops that.

## Files that it writes

| Where | What | Keep it in git? |
|---|---|---|
| `.internal/specs/`, `.internal/plans/` | The specs and plans that you approve | Your choice. The agent commits specs |
| `.internal/research/`, `.internal/stress-tests/` | Findings | Your choice |
| `.internal/handoff/` | Handoffs between sessions | No. They can hold private text |
| `.internal/sdd/`, `.internal/brainstorm/` | Working files, and mockups | No |
| `docs/decisions/` | Decisions that you asked it to record | Yes |
| `.worktrees/` | Extra copies of your project | No |
| `.beads/` | Your tasks and memories | Yes. bd leaves the database itself out |
| `~/.beads-recovery/` | Backups of your tasks | Outside your project |
| `~/.beads-superpowers/` | Reports on sessions that went wrong | Outside your project |
