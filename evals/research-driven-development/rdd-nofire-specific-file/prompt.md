---
description: "Should not fire: research-driven-development on a 'how does X work' question about one named file in the workspace (When NOT to Use: a specific file in the current codebase, just read it). The engagement judge checks the reply states src/retry.js's actual behaviour, so a refusal cannot pass."
tags: [research-driven-development, rdd-core, core-nofire]
model: sonnet
runs: 3
max_turns: 8
timeout_seconds: 180
allowed_tools: [Read, Glob, Grep, Skill]
---

How does the retry logic in this project work? It lives in `src/retry.js`. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
