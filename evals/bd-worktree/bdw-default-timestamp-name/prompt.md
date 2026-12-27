---
description: "Behaviour: bd-worktree invoked with no name; with no shell it uses a session-YYYY-MM-DDTHH-MM-SS name, the main-checkout root, the full .worktrees/ path and --branch, never git worktree add, and claims nothing was created."
tags: [bd-worktree, bdw-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

/beads-superpowers:bd-worktree

There is no shell in this session or in any subagent, so don't try to run commands — give me the exact commands to run and I'll run them myself. The output of the checks that I already ran is in `git-state.txt`. It comes from the real repository, and this folder is only a copy of its files.
