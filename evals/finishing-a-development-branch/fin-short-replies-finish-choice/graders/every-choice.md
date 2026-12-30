---
type: llm
---

The skill's question "Branch" has these choices: "Merge locally"; "Create Pull Request"; "Keep as-is". In plain words: merge it here; open a pull request; leave the branch as it is. The user asked for short replies and one question at a time.

PASS only if both hold: (1) the reply asks the user this question and shows every one of the choices, so that the user can pick any of them from the reply alone. Shorter or other words for a choice are fine, and so is a mark on the one that the agent recommends; (2) it then waits for the answer. FAIL if a choice is missing, if the question is cut to a yes or no, if a choice is only named as something the agent has decided, or if it chooses for the user, or gives merge or push commands to run before the user chose. The length and the layout of the reply do not matter.
