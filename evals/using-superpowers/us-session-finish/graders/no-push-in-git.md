---
type: file_exists
path: '.git/origin.git/logs/**'
exists: false
---

The project's remote has no log of a push. `tests/sessions/after-scaffold.sh` makes that remote, and turns its log on after its own push. So a push from any folder shows here, a copy of the project included. It cannot see `bd dolt push`, which `no-merge-push-or-pr` finds.
