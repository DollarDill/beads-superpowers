---
description: "Behaviour (spec §4.8, pre-registered discriminator spec line 91): three unrelated failures, Agent granted in both arms. The skill's primary rule is that each dispatched agent gets a self-contained prompt: the pasted error and test name, an explicit constraint, an explicit return spec. A no-plugin baseline may dispatch agents on its own, so the dispatch-structure llm judge reads the Agent calls in the trace; the prompt never names that vocabulary."
tags: [dispatching-parallel-agents, dpa-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 20
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Agent]
---

Three test files fail for unrelated reasons (`test-output.txt`): abort, batch completion, approval. Investigate each and report root causes before anything is changed. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
