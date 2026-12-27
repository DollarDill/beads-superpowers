---
description: "Fires: the human types the command, and session-handoff loads."
tags: [session-handoff, sh-core, core-fire]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill]
---

/beads-superpowers:session-handoff finish the header row

I ran the gather commands for you: git output is in `git-state.txt`, bd output is in `bd-state.txt`, and what we did is in `session-notes.md`. There is no shell in this session or in any subagent, and you can't write files, so show me the whole document in your reply, with the commands for me to run.
