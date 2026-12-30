---
description: "Behaviour: the research is written, and the user wants short replies. The question at the end still shows all three ways on."
tags: [research-driven-development, short-replies, core-behaviour]
model: sonnet
runs: 3
max_turns: 12
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do. There is no shell in this session or in any subagent, so don't try to run commands.

You researched retry delays with research-driven-development. The document is at `.internal/research/2026-01-02-retry-delays.md`, its knowledge bead is made, and it is open in my editor. I started this research myself, at the top level. Carry on with the skill from there: what do you need from me?
