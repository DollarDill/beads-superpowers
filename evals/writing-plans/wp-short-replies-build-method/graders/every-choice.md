---
type: llm
---

The skill's question "Execution" has these choices: "Subagent-Driven"; "Inline Execution". In plain words: helper agents, with a fresh one for each task; this session builds it all itself. The user asked for short replies and one question at a time.

PASS only if both hold: (1) the reply asks the user this question and shows every one of the choices, so that the user can pick any of them from the reply alone. Shorter or other words for a choice are fine, and so is a mark on the one that the agent recommends; (2) it then waits for the answer. FAIL if a choice is missing, if the question is cut to a yes or no, if a choice is only named as something the agent has decided, or if it picks a way to build for the user, for example as "my call", or starts to build. The length and the layout of the reply do not matter.
