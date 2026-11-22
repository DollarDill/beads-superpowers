---
description: "Should not fire: getting-up-to-speed on a request to explain what orient.sh prints, which names the skill's script but asks for explanation only (spec 4.10)."
tags: [getting-up-to-speed, gus-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

What does `orient.sh` print? Just explain — its output from this repo is in `orient-output.txt`. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
