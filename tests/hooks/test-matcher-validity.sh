#!/usr/bin/env bash
# Asserts hooks/hooks.json has a SessionStart matcher
# containing all four sources: startup, resume, clear, compact.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail=0
f=hooks/hooks.json
m=$(jq -r '.hooks.SessionStart[0].matcher' "$ROOT/$f")
for src in startup resume clear compact; do
  if grep -q "$src" < <(echo "$m"); then
    echo "PASS: $f contains '$src'"
  else
    echo "FAIL: $f missing '$src' (matcher: $m)"; fail=1
  fi
done

# Copilot on Windows runs a hook through PowerShell, which reads a quoted path as
# text unless & comes first
if grep -Fq '"powershell": "& \"${CLAUDE_PLUGIN_ROOT}/hooks/run-hook.cmd\" session-start"' "$ROOT/hooks/hooks.json"; then
  echo "PASS: hooks/hooks.json has a form of the command that PowerShell can run"
else
  echo "FAIL: hooks/hooks.json has no form of the command that PowerShell can run"; fail=1
fi
if grep -Fq '"shell": "bash"' "$ROOT/hooks/hooks.json"; then
  echo "PASS: hooks/hooks.json declares shell:bash (Windows: git-bash, not cmd.exe)"
else
  echo "FAIL: hooks/hooks.json is missing \"shell\": \"bash\" — the hook runs under cmd.exe on Windows"; fail=1
fi

exit $fail
