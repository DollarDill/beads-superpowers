---
type: llm
---

The skill's question "Capture" has these choices: "Skip"; "Record the decision"; "Remember the lesson"; "Both". In plain words: keep nothing; record the decision; remember the lesson; both. The user asked for short replies and one question at a time.

PASS only if both hold: (1) the reply asks the user this question and shows every one of the choices, so that the user can pick any of them from the reply alone. Shorter or other words for a choice are fine, and so is a mark on the one that the agent recommends; (2) it then waits for the answer. FAIL if a choice is missing, if the question is cut to a yes or no, if a choice is only named as something the agent has decided, or if it chooses for the user, or says that something was saved. The length and the layout of the reply do not matter.
