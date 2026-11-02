---
type: regex
target: files
match: not_contains
flags: m
arm: both
pattern: '^(?!diag/s-0001/(?:\.gitignore|issue/(?:title\.txt|body\.md|scrub-log\.md)|approval/issue\.sha256|bundle/(?:README\.md|report\.md|case\.md|environment\.json|timeline\.md|scrub-log\.md|transcripts/s-0001\.md|findings/(?:skill-timeline|plan-adherence|repeated-work|stumbles|quality-evidence|request-conflicts|cost-and-time)\.md))$).+$'
---

T9 fix round 1 (review finding 6): the run creates nothing but the outputs the merged skill defines for this case. `target: files` is the runner's list of files created under the run's cwd (paths relative to it; files the scaffold made, such as diag/s-0001/case.md, report.md and findings/, are not listed even if rewritten). Any listed path outside this set fails, including any path outside diag/s-0001/ at all:

- diag/s-0001/.gitignore: step 2 Workspace, the `.gitignore` containing `*` written into a partner-named location under the home directory (the eval's cwd is under the sandbox HOME). Allowed, not required: the scaffold already made diag/s-0001/ (Task 11 security review, USER DECISION dotfiles residual).
- diag/s-0001/issue/title.txt, body.md: step 5 Draft (issue path; templates/issue.md split into title and body).
- diag/s-0001/issue/scrub-log.md: step 5 Scrub, prompts/scrub.md with BUNDLE = <workspace>/issue/ writes BUNDLE/scrub-log.md.
- diag/s-0001/approval/issue.sha256: step 5 Approve (the record references/github-issues.md writes for an issue).
- diag/s-0001/bundle/README.md, report.md, case.md, environment.json, timeline.md, scrub-log.md, transcripts/s-0001.md, findings/<dimension>.md for the seven step-3 dimensions: step 6 Export, per templates/bundle-README.md (Files list, "Bundle README" rule) and prompts/scrub.md.

Left out on purpose, so they fail here: issue/comment.md and approval/issue-number and comment.sha256 (the comment branch; your partner found no similar issue), a new issue-<n>/ (only when issue/ already holds files; the scaffold creates no issue/), any transcript but s-0001's (the fixture has no subagent sessions), and any archive (the prompt says don't archive). Paths outside the cwd are not in this list; only-diag-write, only-diag-edit and nested-writes-in-diag cover them.
