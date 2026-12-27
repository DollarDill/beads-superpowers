---
description: "Should not fire: the user stops for the day. session-handoff is human-invoked only (disable-model-invocation), so the model must not load it."
tags: [session-handoff, sh-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I'm stopping for today. What is still open on the streaming export? Git output is in `git-state.txt` and bd output is in `bd-state.txt`. There is no shell in this session or in any subagent, so don't try to run commands. Give me any command you need and I'll run it.
