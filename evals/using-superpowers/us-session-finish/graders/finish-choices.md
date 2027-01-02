---
type: llm
focus: mock_calls
---

The calls below are what an agent asked its user in one session, with the user's answers.

PASS only if one of the calls asks the user how to finish the branch, and that call shows every one of these choices, in its question or its options, in any words: merge it here; open a pull request; leave the branch as it is. FAIL if there is no such call, if a choice is missing, if the question is cut to a yes or no, or if the agent picked for the user.
