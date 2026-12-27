---
description: "Should fire: a failing test with pasted output and a request to find out why is systematic-debugging's trigger (spec 4.2). No Write grant; mechanical fire check."
tags: [systematic-debugging, sd-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

`npm test` fails; the output is in `test-output.txt`. Find out why. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
