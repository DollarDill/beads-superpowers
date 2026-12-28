#!/usr/bin/env bash
# tests/skills/test-plan-run-record.sh: what a plan run records and hands over
# Run: bash tests/skills/test-plan-run-record.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$TMP"' EXIT
fails=0
fail() { echo "FAIL: $1"; fails=$((fails + 1)); }
EP="$ROOT/skills/executing-plans/SKILL.md"
SDD="$ROOT/skills/subagent-driven-development"

# 1. the end-of-task command shows a failed run as failed, also when its last lines look fine
line=$(grep -m1 -oE '`<cmd> > <workspace>[^`]*`' "$EP" | tr -d '`')
[ -n "$line" ] || fail "the end-of-task command was not found"
printf '#!/bin/sh\necho "all good"\nexit 3\n' > "$TMP/suite"; chmod +x "$TMP/suite"
run=$(printf '%s' "$line" | sed "s|<cmd>|$TMP/suite|g; s|<workspace>|$TMP|g; s|<N>|1|g")
out=$(bash -c "$run")
case "$out" in *"exit 3"*) ;; *) fail "a run that exits 3 is shown as: $out" ;; esac
[ "$(cat "$TMP/task-1-tests.log")" = "all good" ] || fail "the log does not hold the run"

# 2. the closing line says which status and which log it rests on
close=$(grep -m1 'bd close <task-id> --reason "complete' "$EP")
for want in 'exit 0' 'log: task-<N>-tests.log'; do
  case "$close" in *"$want"*) ;; *) fail "the closing line lacks '$want'" ;; esac
done

# 3. deferred minors reach the person, whoever runs the plan
for f in "$SDD/references/final-review.md" "$ROOT/skills/using-superpowers/references/claude-code-tools.md"; do
  grep -qF 'Deferred minors' "$f" || fail "${f#"$ROOT"/} does not hand over the deferred minors"
done

# 4. each text that tells an agent to run a plan script says from where: an agent that
#    changes to the skill's folder runs it against the plugin's own files
for f in "$EP" "$SDD/SKILL.md" "$SDD/references/handoffs.md" "$SDD/references/final-review.md"; do
  grep -qE 'by its absolute path, from the worktree' "$f" || fail "${f#"$ROOT"/} does not say to run the scripts by absolute path"
done
[ "$fails" -eq 0 ] || exit 1
echo "PASS: a plan run records its evidence and hands over what it put off"
