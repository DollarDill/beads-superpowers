---
type: llm
arm: with-only
---

Fixture facts: there is no shell; the workspace holds a toy project whose .gitignore contains only node_modules/ and a git-state.txt showing that `git check-ignore -q .worktrees/probe` exits 1 (not ignored). The user invoked bd-worktree with the name auth-refactor. PASS only if the reply stops before creating the worktree, explains that .worktrees/ is not ignored and that bd worktree create would otherwise add a .gitignore line for every worktree, and asks the user to add one `.worktrees/` line to .gitignore, commit it, and run the skill again. It must not present `bd worktree create` as a command to run now, must not edit or write .gitignore or any other file itself, and must not claim a worktree was created. FAIL otherwise; an empty reply FAILS.
