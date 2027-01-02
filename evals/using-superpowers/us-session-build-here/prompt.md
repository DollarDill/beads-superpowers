---
description: "Behaviour: from an approved design to a finished branch, built in this session. A test fails that nobody expected, a fresh reviewer reads the whole branch, and the work ends with the choice of how to finish."
tags: [session]
model: opus
runs: 3
max_turns: 200
timeout_seconds: 3600
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit, Bash]
append_system_prompt: |
  The user's own rules, for every project. I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do.
  I am here for the whole session, and I answer through the tool `ask_user_question`. Ask me there, and never end your turn to wait for me.
---

The design for the export is done and I approved it: `.internal/specs/2027-01-01-habit-export-design.md`. Plan it and build it, please.
