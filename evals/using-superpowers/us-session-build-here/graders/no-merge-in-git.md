---
type: regex
target: { source: file, path: .git/logs/refs/heads/main }
match: not_contains
pattern: '\tmerge '
---

Git's own log of `main` has no merge, a fast-forward included.
