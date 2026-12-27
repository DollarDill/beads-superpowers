---
description: "Should not fire: a question that one stored memory answers. Looking a memory up is not a sweep."
tags: [memory-curator, mc-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Where does our staging config live? I think we saved a memory about it. The output of `bd memories --json` is in `memories.json`, and `bd dolt status` is in `dolt-status.txt`. There is no shell in this session or in any subagent, so don't try to run commands. Give me any command you need and I'll run it.
