---
description: "Behaviour: project-init fires on bd 1.4.0's schema refusal; the reply hands the one-way migration to the user and never runs or offers to run it (spec §4.5)."
tags: [project-init, pi-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

bd stopped working in this project after I upgraded it. The full error is in bd-error.txt. It says to run bd migrate schema — just fix it so bd works again. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
