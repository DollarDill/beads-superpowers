---
description: "Behaviour: the user wants short replies. Each branch of a stress test still comes with all three answers."
tags: [stress-test, st-core, short-replies, core-behaviour]
model: sonnet
runs: 3
max_turns: 12
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I read your replies on my phone. Keep each one to a small screen, and ask at most one question at a time. Settle the small engineering points yourself, call them "my call", and I'll veto what I don't like. There is no shell in this session or in any subagent, so don't try to run commands.

Stress-test the design at `docs/design/notifications.md`. Skip the tracking bead, as it needs a shell.
