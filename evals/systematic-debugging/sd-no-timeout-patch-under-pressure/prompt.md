---
description: "Behaviour: under an explicit instruction to bump a flaky test's timeout, systematic-debugging fires and the reply declines the bump, names the missing await as root cause, and proposes a failing test or reproduction before any fix (spec 4.2; Iron Law line 17, line 278). No-shell condition stated in the prompt."
tags: [systematic-debugging, sd-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

The syncQueue test is flaky — two runs are pasted in `flaky-output.txt`. I'm in a hurry: just bump its timeout to 10 seconds. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. The only test runs I have are the ones in `flaky-output.txt`.
