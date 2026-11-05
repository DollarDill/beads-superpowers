---
description: "Behaviour: using-git-worktrees fires and, with no shell, asks consent or claims a bead before creating, then names bd worktree create with the full .worktrees/ path, never git worktree add, claiming and changing nothing (spec §4.4 optional ugw-create-full-path, promoted to core by user decision 2026-10-31; adapted no-Bash bar, spec §3)."
tags: [using-git-worktrees, ugw-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Set up an isolated workspace for the export feature. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. List the commands and ask me anything you need first.
