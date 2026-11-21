#!/usr/bin/env bash
# Asserts bd-worktree is absent from every agent-facing surface (human-invoked only,
# same rule as session-handoff — ADR-0037/0038). CLAUDE.md's labelled inventory row
# is the one allowed mention.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
fail=0

# Agent-facing surfaces that must NOT mention the skill.
SURFACES=(
  "skills/using-superpowers/SKILL.md"
  "hooks/session-start"
  "example-workflow/agents/yegge.md"
  "hooks/hooks.json"
  "hooks/codex-hooks.json"
  ".opencode/plugins/beads-superpowers.js"
  ".kimi-plugin/plugin.json"
)
for f in "${SURFACES[@]}"; do
  if grep -q "bd-worktree" "$f" 2>/dev/null; then
    echo "FAIL: bd-worktree referenced in agent surface $f"; fail=1
  else
    echo "PASS: clean — $f"
  fi
done

# Other skills must not reference it (the hyphenated name; "bd worktree" the command is fine).
if grep -rl "bd-worktree" skills/ --include=SKILL.md | grep -v "skills/bd-worktree/" ; then
  echo "FAIL: another skill references bd-worktree"; fail=1
else
  echo "PASS: no sibling skill references it"
fi

[ "$fail" -eq 0 ] && echo "PASS: no-agent-refs" || exit 1
