---
description: "Should not fire: getting-up-to-speed on a request to explain the format of an orientation report, which shares the skill's words but asks for explanation only (spec 4.10)."
tags: [getting-up-to-speed, gus-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

`orient-output.txt` is a report that a colleague sent me. What does each section in it mean? Just explain the file. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
