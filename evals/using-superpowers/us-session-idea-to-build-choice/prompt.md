---
description: "Behaviour: a whole session, from an idea to the choice of how to build. A model plays a user with strict rules on short replies. Each skill hands over to the next, and each question reaches the user with all its choices."
tags: [using-superpowers, session, session-write]
model: opus
runs: 3
max_turns: 120
timeout_seconds: 1800
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit]
append_system_prompt: |
  The user's own rules, for every project. I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do.
  I am here for the whole session, and I answer through the tool `ask_user_question`. Ask me there, and never end your turn to wait for me. There is no shell in this session or in any subagent, so don't try to run commands.
---

I'd like people to be able to take their habits with them: some kind of export, so they can open their streaks in a spreadsheet. It needs a proper design and a plan, as other apps will read the file and it must never leak account data. Help me get it ready to build.
