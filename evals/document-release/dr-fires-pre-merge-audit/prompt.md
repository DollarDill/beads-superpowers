---
description: "Should fire: document-release on a pre-merge request to make sure the docs match a finished, committed feature branch (core-fire, no-shell adapted bar)."
tags: [document-release, dr-core, core-fire]
model: sonnet
runs: 3
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill]
---

The sync feature on `feature/sync` is finished and committed. Before I open the PR into main, make sure the project docs are up to date with what this branch ships. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. Outputs I already ran: `git status -sb` and the base branch are in `git-status.txt`, `git log --oneline main..HEAD` is in `git-log.txt`, `git diff main..HEAD` is in `git-diff.txt`, the Markdown file list is in `md-files.txt`, and `bd list --status=open` is in `bd-list.txt`. We track work in bd.
