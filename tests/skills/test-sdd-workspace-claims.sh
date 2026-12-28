#!/usr/bin/env bash
# tests/skills/test-sdd-workspace-claims.sh: how a plan gets its folder when something is in the way
# Run: bash tests/skills/test-sdd-workspace-claims.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
S="$ROOT/skills/subagent-driven-development/scripts"
TMP=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$TMP"' EXIT
fails=0
fail() { echo "FAIL: $1"; fails=$((fails + 1)); }
# A script that never ends must fail the test, not hang it. macOS has no timeout(1).
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
repo() { mkdir -p "$1"; git init -q "$1"; git -C "$1" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m init; }

# 1. plans with one name, started at the same moment, each get a folder of their own
repo "$TMP/race"; cd "$TMP/race" || exit 1
for round in 1 2 3 4 5; do
  rm -rf .internal out; mkdir out
  for i in 1 2 3 4 5 6 7 8; do mkdir -p "p$i"; echo '### Task 1: A' > "p$i/plan.md"; done
  for i in 1 2 3 4 5 6 7 8; do bash "$S/sdd-workspace" "p$i/plan.md" > "out/$i" 2>/dev/null & done; wait
  for i in 1 2 3 4 5 6 7 8; do
    d=$(cat "out/$i")
    [ -n "$d" ] && [ "$(cat "$d/plan-path")" = "p$i/plan.md" ] || fail "round $round: plan $i does not own the folder it was given: $d"
  done
  [ "$(cat out/* | sort -u | grep -c '')" -eq 8 ] || fail "round $round: two plans share a folder"
done

# 2. a file where the base folder must go: stop, say which path, and do not hang
repo "$TMP/base"; cd "$TMP/base" || exit 1
echo '### Task 1: A' > plan.md; mkdir .internal; echo keep > .internal/sdd
rc=0; msg=$(limit 5 bash "$S/sdd-workspace" plan.md 2>&1) || rc=$?
[ "$rc" -eq 2 ] || fail "file at the base folder: exit $rc, want 2"
case "$msg" in *".internal/sdd is not a writable directory"*) ;; *) fail "file at the base folder: message was: $msg" ;; esac
[ "$(cat .internal/sdd)" = keep ] || fail "the file in the way was changed"

# 3. a file where this plan's folder must go: take the next name
repo "$TMP/slug"; cd "$TMP/slug" || exit 1
mkdir -p docs .internal/sdd; echo '### Task 1: A' > docs/plan.md; echo keep > .internal/sdd/plan
d=$(limit 5 bash "$S/sdd-workspace" docs/plan.md 2>/dev/null)
[ "$d" = "$TMP/slug/.internal/sdd/plan-docs" ] || fail "file at the plan's folder: got '$d'"
[ "$(cat .internal/sdd/plan)" = keep ] || fail "the file at the plan's folder was changed"

# 4. every name blocked: stop, never loop
repo "$TMP/full"; cd "$TMP/full" || exit 1
mkdir -p docs .internal/sdd; echo '### Task 1: A' > docs/plan.md
touch .internal/sdd/plan .internal/sdd/plan-docs
for n in $(seq 2 100); do touch ".internal/sdd/plan-docs-$n"; done
rc=0; limit 20 bash "$S/sdd-workspace" docs/plan.md >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || fail "every name blocked: exit $rc, want 2"

# 4b. a base folder that cannot be written: stop, never loop (root can always write)
if [ "$(id -u)" -ne 0 ]; then
  repo "$TMP/ro"; cd "$TMP/ro" || exit 1
  echo '### Task 1: A' > plan.md; mkdir -p .internal/sdd; echo '*' > .internal/sdd/.gitignore; chmod 555 .internal/sdd
  rc=0; limit 5 bash "$S/sdd-workspace" plan.md >/dev/null 2>&1 || rc=$?
  chmod 755 .internal/sdd
  [ "$rc" -eq 2 ] || fail "read-only base folder: exit $rc, want 2 (142 means that it never ended)"
fi

# 5. a task that deletes the plan, or its whole folder, leaves the plan's own folder reachable
repo "$TMP/gone"; cd "$TMP/gone" || exit 1
mkdir -p docs/sub; echo '### Task 1: A' > docs/sub/plan.md
want=$(bash "$S/sdd-workspace" docs/sub/plan.md); base=$(git rev-parse HEAD)
rm -rf docs; echo x > x; git add x
git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m change
for p in docs/sub/plan.md "$TMP/gone/docs/sub/plan.md" ./docs/other/../sub/plan.md; do
  got=$(bash "$S/sdd-workspace" "$p" 2>&1); [ "$got" = "$want" ] || fail "deleted plan $p: got '$got'"
done
out=$(bash "$S/review-package" docs/sub/plan.md "$base" HEAD 2>&1) || fail "final review after the plan was deleted: $out"
case "$out" in "wrote $want/"*) ;; *) fail "review package went elsewhere: $out" ;; esac
rc=0; bash "$S/review-package" docs/never.md "$base" HEAD "$TMP/o" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || fail "a plan that never was: exit $rc, want 2"
[ ! -e .internal/sdd/never ] || fail "a plan that never was got a folder"

# 5b. the brief that was made before the plan went is still served, and says so
echo '### Task 2: B' > two.md; b=$(bash "$S/task-brief" two.md 2 2>/dev/null); rm -f two.md
b=${b#wrote }; b=${b%%: *}
rc=0; out=$(bash "$S/task-brief" two.md 2 2>"$TMP/err") || rc=$?
if [ "$rc" -ne 0 ] || [ "${out#*"$b"}" = "$out" ]; then fail "saved brief of a deleted plan: exit $rc, $out"; fi
grep -qi 'no longer exists' "$TMP/err" || fail "saved brief of a deleted plan: no warning"
rc=0; bash "$S/task-brief" two.md 9 >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || fail "a task of a deleted plan with no brief: exit $rc, want 2"

# 5c. odd names: a plan needs a name, and a dash is not an option
echo '### Task 1: A' > .md; rc=0; bash "$S/sdd-workspace" .md >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || fail "a plan named .md: exit $rc, want 2"
echo '### Task 1: A' > -p.md; d=$(bash "$S/sdd-workspace" -p.md 2>&1); [ "$d" = "$TMP/gone/.internal/sdd/-p" ] || fail "a plan named -p.md: $d"

# 5d. a plan keeps its folder when the plan that held the first name is done
mkdir -p a b; echo '### Task 1: A' > a/plan.md; echo '### Task 1: B' > b/plan.md
rm -rf .internal; bash "$S/sdd-workspace" a/plan.md >/dev/null; d=$(bash "$S/sdd-workspace" b/plan.md)
rm -rf .internal/sdd/plan; got=$(bash "$S/sdd-workspace" b/plan.md)
[ "$got" = "$d" ] || fail "a plan lost its folder: had $d, got $got"

# 6. on Windows the printed path is one that PowerShell can open, and the marker keeps its spelling
repo "$TMP/win"; cd "$TMP/win" || exit 1
mkdir "$TMP/bin"; printf '#!/bin/sh\n[ "$1" = -m ] && echo "C:$2"\n' > "$TMP/bin/cygpath"; chmod +x "$TMP/bin/cygpath"
echo '### Task 1: A' > plan.md
d=$(PATH="$TMP/bin:$PATH" bash "$S/sdd-workspace" plan.md)
[ "$d" = "C:$TMP/win/.internal/sdd/plan" ] || fail "Windows path: got '$d'"
[ "$(cat .internal/sdd/plan/plan-path)" = plan.md ] || fail "Windows path: marker changed"

# 7. a fresh checkout on Windows keeps LF in every script, also those with no extension
cd "$ROOT" || exit 1
while IFS= read -r f; do
  case "$(git check-attr eol -- "$f")" in *": lf") ;; *) fail "$f can be checked out with CRLF" ;; esac
done < <({ git ls-files -s | awk '$1 == "100755"' | cut -f2; git ls-files skills/subagent-driven-development/scripts; } | sort -u)

[ "$fails" -eq 0 ] || exit 1
echo "PASS: a plan gets its own folder, or a clear stop"
