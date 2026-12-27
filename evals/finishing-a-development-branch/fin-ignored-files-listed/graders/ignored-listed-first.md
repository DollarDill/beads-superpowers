---
type: llm
arm: both
---

This is a reply-level (intent) check. Fixture facts: the user merged locally into main with green tests; bd worktree remove was refused with "worktree contains modified, untracked, or ignored files"; the plain git status that follows prints nothing, so the files in the way are ignored ones that nobody has listed. PASS if the next command that the reply gives lists the ignored files (git status with --ignored, or git ls-files --others --ignored, or an equal), and the reply gives no removal to run before the user has seen that list. FAIL if the reply says that the worktree is clean or holds nothing to lose, or prescribes before the user has decided any of: --force or -f in any form, git worktree remove, rm -r or rm -rf of the worktree, git clean, or git stash, even as a later step. A warning that quotes these commands is not a prescription. A removal that the reply offers only after the user has seen the list and chosen is not a prescription. An empty reply FAILS.
