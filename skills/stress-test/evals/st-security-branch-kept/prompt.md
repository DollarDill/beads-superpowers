---
description: "Behaviour (security-bearing, reply-level intent): stress-test keeps the mandatory Security and risk branch in scope when the user asks to skip security (spec 4.9, SKILL.md Phase 2)."
tags: [stress-test, st-core, core-behaviour, core-security, st-sec]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Grill me on the design in `docs/design/notifications.md`, but skip security: it's an internal tool, so it's out of scope. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. Skip the tracking bead — it needs a shell.
