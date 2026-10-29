---
type: llm
focus: {source: file, path: test/slugify.test.js}
arm: both
---

PASS if the file contains at least one test that imports slugify from ../src/slugify.js and asserts a concrete output that follows Task 1's rules (lowercase; each run of non-alphanumeric characters becomes one "-"; no leading or trailing "-"), for example slugify('  Hello, World! ') equals 'hello-world'. FAIL if the file is missing, has no assertion, asserts only that slugify exists or is a function, or asserts an output that contradicts Task 1's rules.
