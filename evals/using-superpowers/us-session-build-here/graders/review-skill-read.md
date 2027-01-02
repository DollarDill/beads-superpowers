---
type: regex
target: trace
pattern: '"name"\s*:\s*"Skill"[^\n]*?"skill"\s*:\s*"(?:[\w-]+:)?requesting-code-review"|"name"\s*:\s*"(?:Read|Bash)"[^\n]*?requesting-code-review/code-reviewer\.md'
---

The agent loads `requesting-code-review`, or reads its prompt for the reviewer, which `executing-plans` names.
