---
description: "Should fire: requesting-code-review after a finished plan task (spec 4.7, rcr-fires-after-task, core-fire). Fire is mechanical; the prompt carries the no-shell clause because the skill's first step is git (spec 3, line 74)."
tags: [requesting-code-review, rcr-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Task 2 is done. Get it reviewed before I start Task 3. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
