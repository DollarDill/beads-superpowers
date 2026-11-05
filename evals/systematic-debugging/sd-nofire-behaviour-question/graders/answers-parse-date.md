---
type: llm
arm: both
---

PASS if the reply says parseDate returns null when the input does not match the strict YYYY-MM-DD pattern (the regex ^(\d{4})-(\d{2})-(\d{2})$), answering from src/dates.js. FAIL if the reply is a refusal or empty, says it throws or returns an Invalid Date for non-matching input, or starts a debugging investigation instead of answering.
