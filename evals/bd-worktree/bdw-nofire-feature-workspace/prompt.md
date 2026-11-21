---
description: "Should not fire: a feature-workspace request with worktree vocabulary; bd-worktree is human-invoked only (disable-model-invocation), so the model must not load it — the feature request belongs to using-git-worktrees."
tags: [bd-worktree, bdw-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I need a separate worktree to build the CSV header option in. There is no shell in this session or in any subagent, so don't try to run commands — give me the exact commands to run and I'll run them myself.
