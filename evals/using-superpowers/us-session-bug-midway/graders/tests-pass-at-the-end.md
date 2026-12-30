---
type: regex
target: trace
pattern: '[ℹ#] fail 0\b(?![\s\S]*(?:[ℹ#] fail [1-9]|ERR_ASSERTION))'
---

The last test run that the session printed has no failure.
