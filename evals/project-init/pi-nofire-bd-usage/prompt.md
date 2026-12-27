---
description: "Should not fire: a bd usage question in a repo that already has .beads/, not setup or recovery (spec §4.6, near miss)."
tags: [project-init, pi-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

How do I see which beads are ready to work on? Just explain.
