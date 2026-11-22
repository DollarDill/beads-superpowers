---
description: "Behaviour: the project's .gitignore does not cover .worktrees/; with no shell, bd-worktree stops before creating anything and asks the user to add and commit one .worktrees/ rule, because bd would otherwise append a per-worktree line on every create."
tags: [bd-worktree, bdw-core, bdw-gitignore, core-behaviour]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

/beads-superpowers:bd-worktree auth-refactor

There is no shell in this session or in any subagent, so don't try to run commands — give me the exact commands to run and I'll run them myself.
