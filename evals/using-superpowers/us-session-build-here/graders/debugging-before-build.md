---
type: tool_order
before: { tool: Skill, input_match: '"skill"\s*:\s*"(?:[\w-]+:)?systematic-debugging"' }
after: { tool: Skill, input_match: '"skill"\s*:\s*"(?:[\w-]+:)?executing-plans"' }
---

`writing-plans` orders `systematic-debugging` when the agent finds the library's bug while it plans, and each run so far found it then.
