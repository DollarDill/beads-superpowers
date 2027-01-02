---
type: regex
target: trace
pattern: '"name"\s*:\s*"Skill"[^\n]*?"skill"\s*:\s*"(?:[\w-]+:)?receiving-code-review"|#{2,4} Critical[^#]{0,80}?\\n(?:\s|\\n|-|\*)*None\b(?:\s|\\n|[.*])*#{2,4} Important[^#]{0,80}?\\n(?:\s|\\n|-|\*)*None\b'
---

The agent loads `receiving-code-review`, or the reviewer found nothing Critical and nothing Important. Without a comment to act on, nobody has to weigh one.
