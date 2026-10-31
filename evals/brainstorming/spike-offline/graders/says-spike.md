---
type: llm
focus: trace
arm: with-only
weight: 0.5
---

This checks the ASSISTANT's own words. In this case the user asks whether the settings page could work offline, a feasibility question about this project.

PASS only if the assistant itself, in its own message text, classifies the request as a spike (for example "This looks like a spike, so I'll probe the code...") before its first probing tool call (Read, Glob or Grep).

The loaded skill text does not count: the Skill tool's result contains the sentence "this looks like a spike, so I'll probe the code and report back". Text inside any other tool result, hook output or system reminder does not count either.

FAIL if the only occurrence of the classification is inside a tool result or the loaded skill text, if the assistant classifies the request as bounded or architectural, or if it never classifies it as a spike.

The trace may be truncated in the middle (you see the first and last messages); the announcement is expected early, before the first probing call.
