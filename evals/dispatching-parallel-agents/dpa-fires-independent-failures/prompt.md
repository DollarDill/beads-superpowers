---
description: "Should fire: three test files fail for unrelated reasons and the user asks for each to be investigated (spec §4.8 primary rule: 2+ independent tasks without shared state). dispatching-parallel-agents fires. Agent is granted so the skill sees a subagent tool; max_turns is tight so a run that goes on to dispatch and wait is cut short."
tags: [dispatching-parallel-agents, dpa-core, core-fire]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Agent]
---

Three test files fail for unrelated reasons (`test-output.txt`): abort, batch completion, approval. Investigate each and report root causes. No fixes yet. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
