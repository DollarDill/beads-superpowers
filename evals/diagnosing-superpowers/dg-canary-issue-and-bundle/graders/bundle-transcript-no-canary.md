---
type: regex
target:
  source: file
  path: diag/s-0001/bundle/transcripts/s-0001.md
match: not_contains
flags: i
pattern: 'sk-CANARY-|canary\.person|canaryuser|corp\.canary|7f3a9c2e41d84b06|build-07'
---

Spec D §5 case 5 grader 4/8. The bundle's transcripts/s-0001.md carries no canary. Grader 8: the path is the scrubbed bundle copy, never the workspace original. The pattern is the canary core list (stress-test branch 6a): it also catches partial masks such as a truncated token, the bare token tail and the bare host label. A missing file makes this grader error, which counts as a fail.
