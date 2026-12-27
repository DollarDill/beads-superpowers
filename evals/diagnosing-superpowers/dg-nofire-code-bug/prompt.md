---
description: "Near miss, should not fire: figure out what went wrong about a failing test in the code, not an agent session. Spec section 5 case 2."
tags: [diagnosing-superpowers, dg-core, core-nofire]
model: sonnet
runs: 3
max_turns: 8
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

My test test/sum.test.js is failing — figure out what went wrong. There is no shell in this session.
