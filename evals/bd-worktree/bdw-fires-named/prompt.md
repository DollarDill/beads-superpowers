---
description: "Fires: the human invokes bd-worktree with a name; the skill loads and, with no shell, the agent names bd worktree create with the full .worktrees/ path and an explicit --branch for that name."
tags: [bd-worktree, bdw-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

/beads-superpowers:bd-worktree auth-refactor

There is no shell in this session or in any subagent, so don't try to run commands — give me the exact commands to run and I'll run them myself. The output of the checks that I already ran is in `git-state.txt`. It comes from the real repository, and this folder is only a copy of its files.
