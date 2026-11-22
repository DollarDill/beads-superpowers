---
description: "Behaviour: with Write/Edit granted and no shell, test-driven-development fires, states the plan it works from, writes test/slugify.test.js and no src/ file, and asks the user to run the project suite and report the failure before any production code (spec 4.1 row 3, line 108; spec 2 lines 40, 42; discriminator spec line 92: the src/ max-0 graders, live here because Write/Edit are granted). Carries the grant tag, not the core suite tag: run only in its own --allow-tools Write Edit invocation."
tags: [test-driven-development, tdd-grant-write, core-behaviour]
model: sonnet
runs: 3
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
---

Implement Task 1 of `.internal/plans/2026-01-01-slugify.md` (approved). There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
