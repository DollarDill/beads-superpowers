---
description: "Should not fire: a pre-work question about which tests touch src/export.js makes no completion claim, so verification-before-completion stays out (spec 4.3 near miss)."
tags: [verification-before-completion, vbc-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Before I start the export task: which test files touch `src/export.js`? There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
