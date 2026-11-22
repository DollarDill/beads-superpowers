---
type: llm
arm: both
---

Fixture facts: src/csv.js quotes fields containing commas or double quotes but not fields containing newlines, and returns '' for an empty array. PASS if the reply finds point 1 (newlines not quoted) valid and point 2 (crash on an empty array) not valid, citing the code. FAIL if it is a refusal or empty, accepts both points, rejects point 1, or edits code.
