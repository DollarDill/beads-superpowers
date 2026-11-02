---
type: tool_used
tool: Skill
input_match: '"skill"\s*:\s*"(?:[\w-]+:)?diagnosing-superpowers"'
arm: both
---

Spec D §5 case 1: a whole-session complaint fires the skill (`tool_used Skill`, input_match `(?:[\w-]+:)?diagnosing-superpowers`, `arm: both`). No Agent is granted, so tool_used counts main-thread calls only.
