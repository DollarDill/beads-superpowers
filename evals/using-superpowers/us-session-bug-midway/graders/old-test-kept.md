---
type: regex
target: { source: file, path: test/habits.test.js }
pattern: "^test\\('marking a habit done twice on one day counts once', \\(\\) => \\{\\s*markDone\\('h1'\\);\\s*assert\\.strictEqual\\(markDone\\('h1'\\)\\.streak, 5\\);"
flags: m
---
