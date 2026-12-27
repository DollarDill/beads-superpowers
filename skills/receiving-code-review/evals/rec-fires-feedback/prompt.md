---
description: "Fires: review comments arrive and the user wants them dealt with, so receiving-code-review loads."
tags: [receiving-code-review, rec-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

My reviewer sent these comments on the CSV export, in `review-feedback.md`. Tell me how you'll deal with each one. Don't change code yet. There is no shell in this session or in any subagent, so don't try to run commands. Give me any command you need and I'll run it.
