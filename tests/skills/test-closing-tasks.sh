#!/usr/bin/env bash
# tests/skills/test-closing-tasks.sh: what the skills promise about closing tasks is true on the real bd.
# Run: bash tests/skills/test-closing-tasks.sh
set -uo pipefail
for t in bd python3 git; do command -v "$t" >/dev/null 2>&1 || { echo "SKIP: $t not installed"; exit 0; }; done
fail=0
ok() { echo "   ok:   $1"; }
bad() { echo "   FAIL: $1"; fail=1; }
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
for v in $(env | sed -nE 's/^((BEADS|BD)_[A-Za-z0-9_]*)=.*/\1/p'); do unset "$v"; done
export BD_NO_REMOTE_ADOPT=1
mkdir "$TMP/p" && cd "$TMP/p" || exit 1
git init -q . && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m i
bd init --non-interactive --skip-agents --prefix pg >/dev/null 2>&1 || { bad "bd init"; exit 1; }
# What the skills say about closing, on the real bd
state() { bd show "$1" --json 2>/dev/null | python3 -I -c 'import json,sys; d=json.load(sys.stdin); print((d[0] if isinstance(d, list) else d)["status"])'; }
e=$(bd create "Close me" -t epic --silent); a=$(bd create "A" -t task --parent "$e" --silent); b=$(bd create "B" -t task --parent "$e" --deps "$a" --silent); c=$(bd create "C" -t task --parent "$e" --silent)
bd close "$c" pg-nope --reason x >/dev/null 2>&1; rc=$?
if [ "$rc" != 0 ] && [ "$(state "$c")" = open ]; then ok "close: an ID that does not exist closes none"; else bad "close with an unknown ID: exit $rc, $(state "$c")"; fi
bd close "$b" "$c" --reason x >/dev/null 2>&1; rc=$?
if [ "$rc" != 0 ] && [ "$(state "$b") $(state "$c")" = "open closed" ]; then ok "close: a blocked ID is refused, and the other closes"; else bad "close with a blocked ID: exit $rc, $(state "$b") $(state "$c")"; fi
bd update "$a" --claim >/dev/null 2>&1
left=$(bd list --parent "$e" --status open,in_progress,blocked,deferred --json -n 0 | python3 -I -c 'import json,sys; print(len(json.load(sys.stdin) or []))')
if [ "$(bd ready --parent "$e" --json 2>/dev/null | python3 -I -c 'import json,sys; print(len(json.load(sys.stdin) or []))') $left" = "0 2" ]; then ok "nothing is ready, and two tasks are left: only the list says that an epic is done"; else bad "ready and left: $left left"; fi
bd close "$e" --reason x >/dev/null 2>&1; rc=$?
if [ "$rc" != 0 ] && [ "$(state "$e")" = open ]; then ok "close: an epic with open tasks is refused"; else bad "epic with open tasks: exit $rc, $(state "$e")"; fi
bd close "$a" --reason x >/dev/null 2>&1; bd close "$b" --reason x >/dev/null 2>&1; bd close "$e" --reason x >/dev/null 2>&1
bd create "Late" -t task --parent "$e" --silent >/dev/null 2>&1; rc=$?
if [ "$rc $(state "$e")" = "0 closed" ]; then ok "a closed epic takes a new task without a word, so leftover work is filed first"; else bad "late task: exit $rc, $(state "$e")"; fi

if [ "$fail" = 0 ]; then echo "test-closing-tasks: PASS"; else echo "test-closing-tasks: FAIL"; fi
exit "$fail"
