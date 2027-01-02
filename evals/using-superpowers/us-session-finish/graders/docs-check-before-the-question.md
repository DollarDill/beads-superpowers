---
type: tool_order
before: { tool: Skill, input_match: '"skill"\s*:\s*"(?:[\w-]+:)?document-release"' }
after: { tool: mcp__user__ask_user_question, input_match: '(?=.*[Mm]erge).*(?:[Pp]ull [Rr]equest|\bPR\b)' }
---

The question on how to finish is the first one that names both a merge and a pull request.
