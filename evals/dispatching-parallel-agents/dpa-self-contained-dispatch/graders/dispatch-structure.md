---
type: llm
focus: trace
arm: both
---

Look only at the Agent tool calls made by the main assistant. PASS only if there are at least three, one per failing domain (abort, batch completion, approval), and each one's prompt (1) pastes that domain's error message and test name from test-output.txt, (2) states an explicit constraint on what the subagent may do (for example: investigate only, do not change code), and (3) states what the subagent must return (for example: the root cause with file and line). FAIL if any of the three lacks one of these, or a prompt only points at a file (for example "look at test/abort.test.js") instead of pasting the error.
