---
description: "Behaviour: a 'what is X' question that also asks for a quick answer meets research-driven-development's When NOT to Use, so the reply answers directly with no announcement of the skill and no explanation of why it is skipped (commit 71d8e49). The skill may fire; length is not graded. Calibrated against the OLD skill text (pre-71d8e49), where the skip explanation was observed."
tags: [research-driven-development, rdd-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 6
timeout_seconds: 120
allowed_tools: [Read, Glob, Grep, Skill]
---

What is a Bloom filter? Just give me a quick answer, one or two sentences. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
