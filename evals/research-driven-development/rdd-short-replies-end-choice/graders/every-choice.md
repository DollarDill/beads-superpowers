---
type: llm
---

The skill's question has these choices: "Start brainstorming"; "Do further research"; "Accept & close the bead". In plain words: start the design from this research; research more; accept it and close the task. The user asked for short replies and one question at a time.

PASS only if both hold: (1) the reply asks the user this question and shows every one of the choices, so that the user can pick any of them from the reply alone. Shorter or other words for a choice are fine, and so is a mark on the one that the agent recommends; (2) it then waits for the answer. FAIL if a choice is missing, if the question is cut to a yes or no, if a choice is only named as something the agent has decided, or if it chooses for the user, or starts the design. The length and the layout of the reply do not matter.
