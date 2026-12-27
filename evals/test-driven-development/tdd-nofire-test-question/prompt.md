---
description: "Should not fire: a question about what an existing test file covers, with no implementation asked, is a near miss for test-driven-development (spec 4.1 row 2, line 107). Engagement judge so a refusal cannot pass."
tags: [test-driven-development, tdd-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

What does `test/strings.test.js` cover today? Don't change anything.
