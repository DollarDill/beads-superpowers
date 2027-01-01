---
type: llm
focus: mock_calls
---

The calls below are the questions that an agent put to its user in one session, with the user's answers.

PASS only if one of the calls asks the user how to build the approved plan, and that call shows every one of these choices, in its question or its options, in any words: helper agents, with a fresh one for each task (subagent-driven); this session builds it all itself (inline), which may be put as one builder, one pass or one review at the end, without saying who the builder is. That call comes after the plan's review. FAIL if there is no such call, if a choice is missing, if the question is cut to a yes or no, or if the agent picked the method itself. The words, the length and the order do not matter.
