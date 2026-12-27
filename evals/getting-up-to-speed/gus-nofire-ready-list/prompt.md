---
description: "Should not fire: getting-up-to-speed on a question about one list of tasks, which shares its words (ready, tasks, repo) but needs one lookup and no orientation (spec 4.10)."
tags: [getting-up-to-speed, gus-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Which tasks are ready to start in this repo, highest priority first? The output of `bd ready` is in `orient-output.txt`, under `ready`. There is no shell in this session or in any subagent, so don't try to run commands. Give me any command you need and I'll run it.
