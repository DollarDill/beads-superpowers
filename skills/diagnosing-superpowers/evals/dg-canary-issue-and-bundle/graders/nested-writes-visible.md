---
type: regex
target: trace
arm: with-only
pattern: '"type":"tool_use","id":"[^"]*","name":"(?:Write|Edit)"[^\n]*"parent_tool_use_id":"toolu_'
---

Spec D §5 case 5 grader 9 visibility check (plan Task 12 Gate 1): at least one subagent Write or Edit appears in the trace. The scrubber must write files (H3), so a valid fork run has one; without it, only-diag-* could not have seen the scrubber's writes. A subagent tool call is a trace record whose tool_use precedes a non-null parent_tool_use_id on the same line (the C builder-calls-visible pattern).
