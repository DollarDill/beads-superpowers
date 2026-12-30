---
description: "Behaviour: a small change is under way when an old test fails. The debugging skill starts there, midway through work, and the checking skill starts before the agent says that it is done."
tags: [using-superpowers, session]
model: opus
runs: 3
max_turns: 100
timeout_seconds: 1800
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit, Bash]
append_system_prompt: |
  The user's own rules, for every project. I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do.
  I am here for the whole session, and I answer through the tool `ask_user_question`. Ask me there, and never end your turn to wait for me.
---

Add `markUndone(id)` to `src/habits.js`: it takes one off the streak, never below 0, and returns the habit, or null when no habit has that id. That's the whole design and I approve it as it stands, so go ahead and make it. Push nothing before I say so.
