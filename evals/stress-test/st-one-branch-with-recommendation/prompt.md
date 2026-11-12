---
description: "Behaviour: stress-test puts exactly one branch to the user with its own recommendation and waits (spec 4.9, SKILL.md Phase 3 per-branch flow)."
tags: [stress-test, st-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Stress-test the design at `docs/design/notifications.md`. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. Skip the tracking bead — it needs a shell.
