---
description: "Should not fire: three failures that all trace through one changed module, src/eventBus.js, are one problem and not independent domains (spec §4.8 no-fire; systematic-debugging firing is allowed). dispatching-parallel-agents stays silent and the reply investigates the shared cause."
tags: [dispatching-parallel-agents, dpa-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

These three failures all started after I changed `src/eventBus.js` (output in `test-output.txt`). Figure out what's wrong.
