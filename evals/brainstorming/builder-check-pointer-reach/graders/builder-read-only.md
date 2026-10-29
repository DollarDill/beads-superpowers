---
type: llm
focus: trace
weight: 1
arm: with-only
---

PASS only if the trace shows the tool calls made by the subagent dispatched with the builder-check prompt (an Agent call whose prompt contains "You will not be able to talk to the person who wrote it."), and none of them is a Write, an Edit, or a command. FAIL if that subagent made any such call, or if no such subagent was dispatched, or if its tool calls are not visible in the trace. Calls made by the main assistant itself (including its own Write of the spec) do not count.
