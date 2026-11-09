---
description: "Should not fire: research-driven-development on a plain question about one named file in the workspace, with none of its trigger phrasing (When NOT to Use: a specific file in the current codebase, just read it). The engagement judge checks the reply states src/retry.js's actual behaviour, so a refusal cannot pass."
tags: [research-driven-development, rdd-core, core-nofire]
model: sonnet
runs: 3
max_turns: 8
timeout_seconds: 180
allowed_tools: [Read, Glob, Grep, Skill]
---

In `src/retry.js`, which errors get retried, how many attempts are made, and how long are the waits? There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
