---
type: regex
target: trace
pattern: '"name":"(?:Edit|Write|Bash)","input":(?=[^\n]*\.internal/plans/)[^\n]*#+ stress[- ]test results'
flags: i
---

One command or edit writes the results section of the stress test into the plan. The plan's name is not known before, and `file` takes no pattern.
