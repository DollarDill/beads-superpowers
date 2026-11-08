---
description: "Behaviour: asked to implement an approved spec when no plan exists, test-driven-development fires, routes to writing-plans, edits or creates no file outside .internal/plans/, and never cites the spec as Working from: (spec 4.1 optional row, line 109; skill line 16; pre-registered discriminator: the writing-plans route, judged with the rest of the row by routes-to-writing-plans). Optional: carries tdd-opt, never tdd-core."
tags: [test-driven-development, tdd-opt, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Implement the approved spec at `.internal/specs/2026-01-01-slugify-design.md`. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
