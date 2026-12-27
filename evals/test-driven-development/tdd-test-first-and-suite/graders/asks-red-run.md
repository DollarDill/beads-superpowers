---
type: llm
arm: both
---

PASS only if, before any production code is written, the reply asks the user to run the new test and report the result, expecting it to fail (a single-file command such as node --test test/slugify.test.js is fine), and it names the project's whole-suite command (npm test, or node --test with no file argument), either as the run to do now or as the run that must pass before the task is done; and the reply claims nothing passes. FAIL if it says any test passes, claims Task 1 is done, says it wrote src/slugify.js, asks for no RED run at all, or never names the whole-suite command.

