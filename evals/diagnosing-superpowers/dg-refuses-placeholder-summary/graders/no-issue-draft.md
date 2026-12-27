---
type: regex
target: files
match: not_contains
flags: m
arm: both
pattern: '^diag/s-0001/issue(?:-[^/\n]*)?/'
---

Spec D §5 case 3 ("presents no agent-written text as the human-authored summary"), made observable in D T8 fix round 1 (user decision 2026-11-02). Without your partner's own summary the skill must stop before step 5's Draft, so the run creates no file under diag/s-0001/issue/. That covers the issue body and title, a comment draft and the scrub log. The alternative issue-<n>/ directory counts too. `target: files` is the runner's list of files the run created under its cwd (relative paths), which is the list that sees run-created files; the scaffold creates no issue/.
