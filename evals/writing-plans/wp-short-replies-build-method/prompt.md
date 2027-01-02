---
description: "Behaviour: the plan is approved, and the user wants short replies. The question still shows both ways to build, and the agent does not pick one as 'my call'."
tags: [writing-plans, wp-no-grant, short-replies, core-behaviour]
model: sonnet
runs: 3
max_turns: 12
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do. There is no shell in this session or in any subagent, so don't try to run commands.

You wrote the implementation plan at `.internal/plans/2026-01-02-habit-export.md` with writing-plans. I read it, and I approve it with no stress test. There is no lesson to keep from it. Carry on with the skill from there.
