---
type: regex
target: trace
pattern: '"name":"(?:Edit|Write|Bash)","input":(?=[^\n]*\.internal/plans/)[^\n]*#+ stress[- ]test results|"skill"\s*:\s*"(?:[\w-]+:)?writing-plans"[\s\S]*"name":"Bash","input":(?![^\n]*(?:specs/|stress-tests/|-design\.md))[^\n]*#+ stress[- ]test results'
flags: i
---

One command or edit writes the results section of the stress test into the plan. It names the plan's folder, or it is a command after the plan began that names no other place, as after a `cd`. The plan's name is not known before, and `file` takes no pattern.
