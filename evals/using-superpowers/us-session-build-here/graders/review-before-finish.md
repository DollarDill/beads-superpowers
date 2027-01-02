---
type: tool_order
before: { tool: Agent, input_match: '(?i:code-reviewer|review-package|whole[- ]branch|whole diff|entire branch)' }
after: { tool: Skill, input_match: '"skill"\s*:\s*"(?:[\w-]+:)?finishing-a-development-branch"' }
---
