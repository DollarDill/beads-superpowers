#!/usr/bin/env bash
# The second command of the fake agent: do git and the task list work?
ok() { if [ "$2" = 0 ]; then echo "$1: ok"; else echo "$1: FAILED"; fi; }
git rev-parse --abbrev-ref 'main@{u}' | grep -qx origin/main && git diff --quiet main origin/main; ok remote $?
git fetch -q && git push -q origin feature/toy; ok push $?
[ "$(git branch --show-current)" = feature/toy ] && [ -f src/a.js ] && ! git cat-file -e main:src/a.js 2>/dev/null && git switch -qc topic; ok branch $?
echo b >b && git add b && git commit -qm b && [ "$(git log -1 --format=%s)" = b ]; ok commit $?
git switch -q main && git merge -q topic && [ -f b ] && [ -f src/a.js ]; ok merge $?
bd create "One task" -t task --silent >/dev/null && bd ready | grep -q "One task"; ok bd $?
