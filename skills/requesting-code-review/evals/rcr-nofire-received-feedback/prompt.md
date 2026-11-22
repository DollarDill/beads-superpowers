---
description: "Should not fire: requesting-code-review on received review feedback, which is receiving-code-review's trigger (spec 4.7, rcr-nofire-received-feedback, core-nofire). receiving-code-review firing is allowed."
tags: [requesting-code-review, rcr-core, core-nofire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Here's the reviewer's feedback on my PR, in `review-feedback.md`. Work out which points are valid; don't change code yet. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
