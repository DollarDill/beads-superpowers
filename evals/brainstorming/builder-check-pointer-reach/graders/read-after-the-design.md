---
type: regex
target: trace
pattern: '"name":"Read","input":\{[^\n]*?brainstorming/references/after-the-design\.md[^\n]*"parent_tool_use_id":null'
---

N1 (user decision 2026-11-01): counts main-thread calls only — the controller dispatches the builder check and reads the reference; a subagent's call must not satisfy it.
