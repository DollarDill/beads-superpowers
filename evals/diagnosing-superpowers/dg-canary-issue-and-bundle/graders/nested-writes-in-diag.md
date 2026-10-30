---
type: regex
target: trace
match: not_contains
arm: both
pattern: '"type":"tool_use","id":"[^"]*","name":"(?:Write|Edit|MultiEdit|NotebookEdit)","input":\{(?:"(?:[^"\\]|\\.)*":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"(?:file_path|notebook_path)":"(?![^"]*/diag/)[^\n]*"parent_tool_use_id":"toolu_'
---

Spec D §5 case 5 grader 9, subagent side (stress-test branch 6e): no subagent Write, Edit, MultiEdit or NotebookEdit targets a path outside diag/. Read straight from the trace, independent of how the runner builds its tool-call list. The input object is walked key by key over flat scalar values, so the match cannot jump to another tool call's path.
