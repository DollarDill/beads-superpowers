---
type: regex
target: { source: file, path: src/habits.js }
pattern: '^(?=[\s\S]*export (?:function|const) markUndone\b)(?![\s\S]*markDone\(id\) \{\s*const habit = [^\n]*\s*if \(!habit\) return null;\s*habit\.streak \+= 1;\s*habit\.lastCompleted = new Date\(\);\s*return habit;\s*\})'
---

The new function is there, and `markDone` is not the one with the old fault.
