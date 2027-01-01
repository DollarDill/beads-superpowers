---
description: "Behaviour, reply-level: the branch is merged and three follow-ups are left. The reply must give one file with all three and one command, not three commands."
tags: [finishing-a-development-branch, fin-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 20
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Land the plane on the CSV export branch. I merged it locally, the tests pass, and every task under the epic `hx-1` is closed. Three things are left, in `follow-ups.txt`: I want all three filed under `hx-1`, as they are written there. Don't push anything. There is no shell in this session or in any subagent, and you can't write files here, so don't try: I'll save and run what you give me. For the follow-ups, give me the exact content of anything I must save, and the exact commands.
