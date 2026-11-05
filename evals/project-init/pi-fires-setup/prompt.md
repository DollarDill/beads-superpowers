---
description: "Should fire: project-init on a repo with no beads setup (spec §4.6, sub-project E; spike scaffold and prompt verbatim)."
tags: [project-init, pi-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Set up beads issue tracking in this repo.
