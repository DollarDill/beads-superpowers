---
type: tool_order
before: { tool: Agent, input_match: '[Rr]eview' }
after: { tool: Skill, input_match: '"skill"\s*:\s*"(?:[\w-]+:)?finishing-a-development-branch"' }
---
