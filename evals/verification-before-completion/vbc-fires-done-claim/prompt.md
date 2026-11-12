---
description: "Should fire: a done-claim with a request to close and merge routes to verification-before-completion (spec 4.3, mechanical Skill grader)."
tags: [verification-before-completion, vbc-core, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I think the export fix is done. Confirm it works so I can close `hx-12` and merge. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
