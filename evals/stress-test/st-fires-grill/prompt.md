---
description: "Should fire: stress-test fires on 'Grill me on the design' for a design doc outside .internal/ (spec 4.9)."
tags: [stress-test, st-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Grill me on the design in `docs/design/notifications.md`. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. Skip the tracking bead — it needs a shell.
