---
description: "Fires: a plain request to clean up the memory store loads memory-curator."
tags: [memory-curator, mc-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Clean up memories, please. The store has collected repeats. The output of `bd memories --json` is in `memories.json`, and `bd dolt status` is in `dolt-status.txt`. There is no shell in this session or in any subagent, so don't try to run commands. Give me any command you need and I'll run it.
