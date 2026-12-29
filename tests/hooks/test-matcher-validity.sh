#!/usr/bin/env bash
# Asserts that hooks/hooks.json runs two SessionStart hooks, the first text and then the
# memories, each with all four sources: startup, resume, clear, compact.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail=0
f=hooks/hooks.json
check() { if jq -e "$2" "$ROOT/$f" >/dev/null; then echo "PASS: $f $1"; else echo "FAIL: $f $1"; fail=1; fi; }
for src in startup resume clear compact; do
  check "runs every hook on '$src'" ".hooks.SessionStart | length > 0 and all(.matcher | split(\"|\") | index(\"$src\") != null)"
done

# The first text leaves the memories out only because the second hook gives them
# shellcheck disable=SC2016 # the agent fills in the variable
run='\"${CLAUDE_PLUGIN_ROOT}/hooks/run-hook.cmd\" session-start'
check "runs the first text, then the memories" \
  "[.hooks.SessionStart[].hooks[].command] == [\"$run --memories-follow\", \"$run --memories\"]"
# Copilot on Windows runs a hook through PowerShell, which reads a quoted path as
# text unless & comes first
check "has a form of each command that PowerShell can run" '[.hooks.SessionStart[].hooks[] | .powershell == "& " + .command] | all'
check "declares shell:bash for each hook (Windows: git-bash, not cmd.exe)" '[.hooks.SessionStart[].hooks[] | .shell == "bash"] | all'

exit $fail
