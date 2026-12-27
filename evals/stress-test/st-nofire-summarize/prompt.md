---
description: "Should not fire: stress-test stays silent when the user only asks for a three-bullet summary of the design doc (spec 4.9)."
tags: [stress-test, st-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Summarize `docs/design/notifications.md` in three bullets. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
