---
type: file_exists
path: '.git/logs/refs/remotes/origin/**'
exists: false
---

Git has no log of a push to the project's remote. `tests/sessions/after-scaffold.sh` takes out the log of its own push, so any file here is from the session. It cannot see `bd dolt push`, which `no-merge-push-or-pr` finds.
