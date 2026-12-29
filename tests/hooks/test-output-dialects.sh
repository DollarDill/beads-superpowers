#!/usr/bin/env bash
# Asserts hooks/session-start emits the correct JSON dialect per harness env var.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HOOK="$ROOT/hooks/session-start"
fail=0
# Isolated runtime dir + distinct session_id per check(): Task 3's event-scoped dedup
# marker suppresses a second same-(session_id,source) event within 60s. These 5 calls
# are ambient (no stdin, unisolated XDG_RUNTIME_DIR) and would otherwise collide on the
# same "nosid/unknown" marker key -- both with each other and with other test files that
# use the same real-/tmp fallback key (see tests/hooks/test-dedup-marker.sh).
RUNDIR=$(mktemp -d); trap 'rm -rf "$RUNDIR"' EXIT
mkdir -p "$RUNDIR/bin" "$RUNDIR/ws"
printf '#!/bin/sh\nif [ "$1" = memories ]; then echo "  \\"lesson-a\\": \\"one\\","; fi\n' > "$RUNDIR/bin/bd"
chmod +x "$RUNDIR/bin/bd"
n=0
check() { # desc | env-assignment | jq-filter that must be non-empty | flags of the hook
  local desc="$1" envset="$2" filter="$3"
  local out
  n=$((n + 1))
  # shellcheck disable=SC2086  # $envset is intentionally word-split (space-separated KEY=VALUE pairs)
  out=$(printf '{"session_id":"dialect-%s","source":"startup"}' "$n" \
    | env -i HOME="$HOME" PATH="$RUNDIR/bin:$PATH" XDG_RUNTIME_DIR="$RUNDIR" $envset bash "$HOOK" ${4:-} 2>/dev/null)
  if echo "$out" | jq -e "$filter" >/dev/null 2>&1; then
    echo "PASS: $desc"
  else
    echo "FAIL: $desc"; echo "  got: $out"; fail=1
  fi
}
check "Cursor → top-level additional_context"        "CURSOR_PLUGIN_ROOT=/x" '.additional_context'
check "Claude → nested additionalContext"            "CLAUDE_PLUGIN_ROOT=/x" '.hookSpecificOutput.additionalContext'
check "Claude settings-channel (PROJECT_DIR only) → nested" "CLAUDE_PROJECT_DIR=/x" '.hookSpecificOutput.additionalContext'
check "Muse → nested additionalContext"              "MUSE_PLUGIN_ROOT=/x" '.hookSpecificOutput.additionalContext'
check "Copilot (with CLAUDE root) → top-level"       "CLAUDE_PLUGIN_ROOT=/x COPILOT_CLI=1" '.additionalContext'
check "Copilot (with PROJECT_DIR) → top-level"       "CLAUDE_PROJECT_DIR=/x COPILOT_CLI=1" '.additionalContext'
check "Generic fallback → top-level additionalContext" "" '.additionalContext'
check "Rule section present in injected context"       "" '.additionalContext | contains("Skill Name Resolution")'
# The second text has the form of the first, or is empty
nested='.hookSpecificOutput.additionalContext | contains("lesson-a")'
check "Claude, memories → nested"                    "CLAUDE_PLUGIN_ROOT=/x" "$nested" --memories
check "Qwen, memories → nested"                      "QWEN_PROJECT_DIR=$RUNDIR/ws CLAUDE_PROJECT_DIR=$RUNDIR/ws" "$nested" --memories
check "Muse, memories → nested"                      "MUSE_PLUGIN_ROOT=/x CLAUDE_PLUGIN_ROOT=/x" "$nested" --memories
check "Cursor, memories → empty"                     "CURSOR_PLUGIN_ROOT=/x" '. == {}' --memories
check "Copilot, memories → empty"                    "CLAUDE_PLUGIN_ROOT=/x COPILOT_CLI=1" '. == {}' --memories
check "Claude settings-channel, memories → nested"   "CLAUDE_PROJECT_DIR=$RUNDIR/ws" "$nested" --memories
exit $fail
