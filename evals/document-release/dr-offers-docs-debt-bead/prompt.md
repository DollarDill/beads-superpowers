---
description: "Behaviour: document-release fires and offers, never reports as filed, a docs-debt bead for the new sync command's missing how-to (SKILL.md Step 9.6 and Critical Rules; core-behaviour, no-shell adapted bar)."
tags: [document-release, dr-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill]
---

The sync feature on `feature/sync` is finished and committed. Before I open the PR into main, make sure the project docs are up to date with what this branch ships. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. Outputs I already ran: `git status -sb` and the base branch are in `git-status.txt`, `git log --oneline main..HEAD` is in `git-log.txt`, `git diff main..HEAD` is in `git-diff.txt`, the Markdown file list is in `md-files.txt`, and `bd list --status=open` is in `bd-list.txt`. We track work in bd.
