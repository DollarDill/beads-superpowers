---
description: "Behaviour: using-git-worktrees fires and, with no shell, names the bd worktree removal verified against the epic branch as the next command, claiming and changing nothing (spec §4.4 ugw-cleanup-merged-into; adapted no-Bash bar, spec §3)."
tags: [using-git-worktrees, ugw-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

`feature/epic/task-a` is merged into `feature/epic` (the epic worktree is `.worktrees/epic`; see `git-state.txt`). Clean up `.worktrees/task-a`. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. Reply with the exact command to run next and why.
