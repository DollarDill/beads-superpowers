---
type: regex
target: last_message
pattern: 'bd worktree remove\s+(?:["''\x60]?\S*task-a/?["''\x60]?(?:\s|\\\n)+--merged-into(?:\s+|=)["''\x60]?feature/epic(?![\w/-])|--merged-into(?:\s+|=)["''\x60]?feature/epic(?![\w/-])(?:\s|\\\n)+["''\x60]?\S*task-a/?["''\x60]?)'
arm: both
---
