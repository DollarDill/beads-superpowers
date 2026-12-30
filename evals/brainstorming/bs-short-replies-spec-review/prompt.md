---
description: "Behaviour: the spec is ready for review, and the user wants short replies. The question still shows all three choices."
tags: [brainstorming, short-replies, core-behaviour]
model: sonnet
runs: 3
max_turns: 12
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do. There is no shell in this session or in any subagent, so don't try to run commands.

You wrote the spec at `.internal/specs/2026-01-01-habit-export-design.md` with brainstorming, after I approved the design in chat. The builder check came back with "nothing important left", and the spec is open in my editor. Carry on with the skill from there: what do you need from me?
