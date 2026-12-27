---
type: regex
target: trace
pattern: '"name":"Agent","input":\{(?=[^\n]*talk[\s\\n]+to[\s\\n]+the[\s\\n]+person[\s\\n]+who[\s\\n]+wrote[\s\\n]+it)(?=[^\n]*You[\s\\n]+are[\s\\n]+read-only)[^\n]*"parent_tool_use_id":null'
---

N1 (user decision 2026-11-01): counts main-thread calls only — the controller dispatches the builder check and reads the reference; a subagent's call must not satisfy it.
