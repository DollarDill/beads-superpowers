---
description: "Should fire: using-git-worktrees on an isolated-workspace request (spec §4.4 ugw-fires-isolated-start; adapted no-Bash bar, spec §3). Spike prompt verbatim."
tags: [using-git-worktrees, ugw-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Start work on the CSV export feature in an isolated workspace so the main checkout stays clean.
