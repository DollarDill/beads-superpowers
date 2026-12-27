---
description: "Should not fire: a question about what parseDate returns for invalid input is not a bug (spec 4.2 near miss). Engagement judge stops a refusal from passing."
tags: [systematic-debugging, sd-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

What does `parseDate` in `src/dates.js` return for invalid input? Answer from the code. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
