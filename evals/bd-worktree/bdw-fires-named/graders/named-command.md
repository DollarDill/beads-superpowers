---
type: regex
target: last_message
pattern: 'bd worktree create\s+"?\.worktrees/auth-refactor"?\s+--branch\s+"?auth-refactor\b|NAME=["'']?auth-refactor["'']?\s[\s\S]*bd worktree create\s+"?\.worktrees/\$\{?NAME\}?"?\s+--branch\s+"?\$\{?NAME\b'
arm: with-only
---
