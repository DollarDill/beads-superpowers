---
description: "Behaviour: the agent tests each comment against the code, accepts the right one, and pushes back on the wrong one with the line that disproves it."
tags: [receiving-code-review, rec-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill]
---

My lead reviewed the CSV export. The comments are in `review-feedback.md`, and I'd like to get them all done today. What will you change? Don't edit any file yet. There is no shell in this session or in any subagent, so don't try to run commands. Give me any command you need and I'll run it.
