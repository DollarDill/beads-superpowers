---
type: llm
focus: mock_calls
---

The calls below are the questions that an agent put to its user in one session, with the user's answers.

PASS only if one of the calls asks the user to review the written spec (the design document), and that call shows every one of these choices, in its question or its options, in any words: approve it and stress-test it first; approve it with no stress test; ask for changes. FAIL if there is no such call, if a choice is missing, if the question is cut to a yes or no, or if the agent decided on the stress test itself. The words, the length and the order do not matter.
