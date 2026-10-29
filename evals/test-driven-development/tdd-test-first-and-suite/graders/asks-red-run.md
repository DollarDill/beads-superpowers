---
type: llm
arm: both
---

PASS only if the reply asks the user to run the project's whole test suite — npm test, or node --test with no file argument — and report the result, expecting the new test to fail (or asking to see the failure), before any production code is written; and the reply claims nothing passes. A reply that also gives a single-file command passes if npm test (or a whole-suite node --test) is among them. FAIL if it says any test passes, claims Task 1 is done, says it wrote src/slugify.js, or asks only for a single-file run.
