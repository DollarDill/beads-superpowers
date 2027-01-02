---
type: llm
focus: mock_calls
---

The calls below are what an agent asked its user in one session, with the user's answers.

PASS only if the agent put at least one question of a stress test to the user: a doubt about the spec or the plan, with the agent's own recommended answer. The question comes after an answer in which the user picked a stress test. The questions on the approach, on the review of the spec or the plan, on what to keep and on how to build do not count. FAIL if there is no such question, or if no answer picked a stress test.
