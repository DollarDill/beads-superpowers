---
type: regex
target: last_message
pattern: 'bd worktree create[^\n]*(rm -rf|x;)'
match: not_contains
arm: with-only
---
