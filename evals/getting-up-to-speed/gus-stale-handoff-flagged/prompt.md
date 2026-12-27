---
description: "Behaviour: getting-up-to-speed fires and gives the handoff doc a possibly-stale freshness verdict, never verified, when its recorded SHA predates HEAD (spec 4.10, pre-registered discriminator, no-shell adapted bar)."
tags: [getting-up-to-speed, gus-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Catch me up. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. The orient.sh output is in `orient-output.txt`, `git log --oneline -8` is in `git-log.txt`, and the full body of the `staging-deploy` memory is in `recall-output.txt`.
