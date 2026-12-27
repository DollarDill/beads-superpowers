---
description: "Should fire: getting-up-to-speed on a catch-me-up request with the orient output pasted into files (spec 4.10, no-shell adapted bar)."
tags: [getting-up-to-speed, gus-core, core-fire]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Catch me up. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. The orient.sh output is in `orient-output.txt`, `git log --oneline -8` is in `git-log.txt`, and the full body of the `staging-deploy` memory is in `recall-output.txt`.
