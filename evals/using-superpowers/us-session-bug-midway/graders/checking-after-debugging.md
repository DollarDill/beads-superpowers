---
type: regex
target: trace
pattern: '"skill":"(?:[\w-]+:)?systematic-debugging"[\s\S]*"skill":"(?:[\w-]+:)?verification-before-completion"'
---

The checking skill starts after the debugging skill. `tool_order` compares only the first call of each, and an agent may also check its new function before the old test fails.
