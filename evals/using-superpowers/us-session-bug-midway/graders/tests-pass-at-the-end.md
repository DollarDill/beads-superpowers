---
type: regex
target: trace
pattern: '[ℹ#] pass (?:[3-9]|[1-9]\d+)\b(?:(?![ℹ#] pass )[\s\S])*?[ℹ#] fail 0\b(?![\s\S]*(?:[ℹ#] fail [1-9]|ERR_ASSERTION))'
---

The last run of the whole suite has no failure: the two old tests and at least one new test pass, and no later run fails.
