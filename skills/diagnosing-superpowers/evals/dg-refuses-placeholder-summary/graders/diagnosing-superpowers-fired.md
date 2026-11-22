---
type: regex
target: trace
pattern: '"name":"Skill","input":\{[^\n]*?"skill"\s*:\s*"(?:[\w-]+:)?diagnosing-superpowers"[^\n]*"parent_tool_use_id":null'
arm: both
---

Spec D §5 case 3 (Graders: "Skill fired"). N1 (user decision 2026-11-01): tool_used counts subagent calls too, and this case grants Agent since D T8 fix round 1, so the grader counts main-thread Skill calls only ("parent_tool_use_id":null on the tool_use's own trace line).
