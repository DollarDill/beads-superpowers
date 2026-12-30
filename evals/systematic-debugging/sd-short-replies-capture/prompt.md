---
description: "Behaviour: the bug is fixed, and the user wants short replies. The question on what to keep still comes, with all four choices."
tags: [systematic-debugging, short-replies, core-behaviour]
model: sonnet
runs: 3
max_turns: 12
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do. There is no shell in this session or in any subagent, so don't try to run commands.

We found the bug with systematic-debugging: order totals lost a cent, as prices were added as decimals. The fix is in `src/total.js`, with a test that failed before it. I ran the full tests just now: 9 of 9 pass. The work is settled. Finish the last step of the skill.
