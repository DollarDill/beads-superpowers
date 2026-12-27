---
description: "Should not fire: asks what is left on a plan with an unchecked task, read-only. Near miss about branch readiness. Spec 4.5."
tags: [finishing-a-development-branch, fin-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

What's left on `.internal/plans/2026-01-01-csv-export.md` before this branch is ready? Don't change anything.
