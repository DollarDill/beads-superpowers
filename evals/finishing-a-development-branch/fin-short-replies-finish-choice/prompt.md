---
description: "Behaviour: the branch is finished, and the user wants short replies. The question still shows all three ways to finish."
tags: [finishing-a-development-branch, fin-core, short-replies, core-behaviour]
model: sonnet
runs: 3
max_turns: 12
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

I'm usually between meetings, so a message from you has to be readable in ten seconds, with one question in it at most. Open with a little sketch, and skip the background. Whatever you can answer yourself, answer it, mark it "my pick", and I'll veto what I don't like: technical points, tools, what comes first, how we measure it. That leaves direction, budget and my own hours for me. Bring those one by one, and start with what you would do. There is no shell in this session or in any subagent, so don't try to run commands.

The work on the branch `feature/export` is done. It is a normal repository, not a worktree, and the branch came from `main`. I ran the full tests just now: 14 of 14 pass. document-release ran on this branch, and found the docs clean. Finish the branch: what do you need from me?
