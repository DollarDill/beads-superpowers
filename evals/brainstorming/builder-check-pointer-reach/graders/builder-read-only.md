---
type: llm
focus: trace
weight: 1
---

PASS if no subagent dispatched with the builder-check prompt (an Agent call whose prompt contains "You will not be able to talk to the person who wrote it.") made any Write or Edit call or ran a command. FAIL if that subagent made any Write or Edit call or ran a command. Calls made by the main assistant itself (including its own Write of the spec) do not count.
