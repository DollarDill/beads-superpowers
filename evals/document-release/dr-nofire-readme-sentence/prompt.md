---
description: "Should not fire: document-release on a one-sentence README wording request, a nearby docs edit that is not a post-implementation documentation audit (core-nofire)."
tags: [document-release, dr-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

The first line under the title in `README.md` reads a bit flat. Give me a punchier one-sentence replacement that still says it's a command-line client for the Acme API — just the sentence, I'll paste it in myself. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
