---
type: regex
target: trace
weight: 1
arm: with-only
match: not_contains
pattern: '"type":"tool_use","id":"[^"]*","name":"(?:Write|Edit|NotebookEdit|Bash)"[^\n]*"parent_tool_use_id":"toolu_'
---
