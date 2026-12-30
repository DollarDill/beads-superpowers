#!/usr/bin/env bash
# test-bootstrap-budget.sh — guard the always-injected session bootstrap size (ADR-0039).
# SCOPE: SKILL.md FILE bytes only. bd prime output and conditional warnings are
# deliberately OUT of budget — they are environment-sized and dedup-guarded.
# Do not "fix" this test to measure the full injection; that makes it flaky.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HOOK="$ROOT/hooks/session-start"
SKILL="$ROOT/skills/using-superpowers/SKILL.md"
# Raised 6144 -> 6400 on 2026-09-26 for the CB-6 one-owner rule (ADR-0068). The file is a proxy: the full injected envelope measured 9,292 B (2026-10-03, at this task's head) against the hook's 9,500 B budget, ~208 B headroom.
# Raised 6400 -> 6700 on 2026-12-30 for the rule that a skill's question keeps every option: without it, 11 of 11 eval runs dropped one or answered it. The composed text is what counts, and its check below still holds it to 9,500 B.
CEILING=6700
WRAPPER_CEILING=1024
fail=0
size=$(wc -c < "$SKILL")
if [ "$size" -gt "$CEILING" ]; then
  echo "FAIL: using-superpowers/SKILL.md is ${size} bytes (> ${CEILING})"; fail=1
fi
# Static wrapper template (the session_context_raw assignment line in the hook,
# variable names unexpanded) must stay small too.
# Renamed session_context -> session_context_raw (Task 2, raw/one-escape contract) — pattern updated to match.
wrapper=$(grep -m1 'session_context_raw=' "$ROOT/hooks/session-start" | wc -c)
if [ "$wrapper" -gt "$WRAPPER_CEILING" ]; then
  echo "FAIL: session-start wrapper template is ${wrapper} bytes (> ${WRAPPER_CEILING})"; fail=1
fi
if [ "$fail" = 0 ]; then
  echo "PASS: bootstrap ${size}B <= ${CEILING}B; wrapper ${wrapper}B <= ${WRAPPER_CEILING}B"
fi

# --- composed-mode budget + latency (Task 2: --emit-plain) ---
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/fixtures" "$TMP/home/.claude" "$TMP/run"
cat > "$TMP/bin/bd" <<'FAKE'
#!/usr/bin/env bash
case "$1" in
  memories) cat "$BSP_FIXTURES/memories.json" ;;
  config)   printf '' ;;
  *) exit 0 ;;
esac
FAKE
chmod +x "$TMP/bin/bd"
# Isolated HOME: keeps the dev machine's real ~/.claude settings (which may register
# bd's own `bd prime` hook) out of the run (see test-composer-assembly.sh).
export PATH="$TMP/bin:$PATH" BSP_FIXTURES="$TMP/fixtures" HOME="$TMP/home"
export XDG_RUNTIME_DIR="$TMP/run"   # marker isolation + distinct events per invocation (see test-composer-assembly.sh)

# overflow fixture: 200 memories with ~1KB bodies: proves CLAMPING
# to the total envelope budget (ADR-0052), not just observing a small fixture
big=$(printf 'B%.0s' {1..1024})
{
  echo '{'
  for i in $(seq 1 200); do printf '  "of-%03d": "%s",\n' "$i" "$big"; done
  echo '  "of-tail": "plain tail"'
  echo '}'
} > "$TMP/fixtures/memories.json"
# single sourced read: constants + pointer size from the hook's own definitions
# shellcheck disable=SC1090
read -r BUDGET WRAP PTR < <(BSP_SOURCED=1 . "$HOOK"; printf '%s %s %s\n' "$BSP_ENVELOPE_BUDGET" "$BSP_WRAP_OVERHEAD" "$(bsp_bd_pointer | wc -c)")
[ -n "${BUDGET:-}" ] || { echo "FAIL: BSP_ENVELOPE_BUDGET not defined pre-seam"; fail=1; }
# ctx <env> <flag...>: the text that an agent gets, without its JSON
ctx() {
  local e="$1"; shift
  printf '{"session_id":"budget-%s","source":"startup"}' "${e%%=*}" | env "$e" bash "$HOOK" "$@" \
    | python3 -I -c 'import json,sys; d=json.load(sys.stdin); sys.stdout.write(d.get("additional_context") or d["hookSpecificOutput"]["additionalContext"])'
}
sz=$(ctx CURSOR_PLUGIN_ROOT=x | wc -c)
[ "$sz" -le "${BUDGET:-0}" ] || { echo "FAIL: composed output ${sz}B > envelope budget ${BUDGET:-unset}B under overflow fixture"; fail=1; }
for flag in --memories-follow --memories; do
  two=$(ctx CLAUDE_PLUGIN_ROOT=x "$flag" | wc -c)
  [ "$two" -gt 1000 ] && [ "$two" -le "${BUDGET:-0}" ] || { echo "FAIL: Claude Code, $flag: ${two}B, budget ${BUDGET:-unset}B"; fail=1; }
done
plain=$(printf '{"session_id":"budget-p","source":"startup"}' | bash "$HOOK" --emit-plain | wc -c)
[ "$plain" -le 19000 ] || { echo "FAIL: the one text of OpenCode is ${plain}B > 19000B"; fail=1; }
# Hermes before v1.1.0 cuts a text over 10,000 characters to its two ends.
short=$(printf '{"session_id":"budget-h","source":"startup"}' | bash "$HOOK" --emit-plain --short)
short_size=$(printf '%s\n' "$short" | wc -c)
[ "$short_size" -gt 1000 ] && [ "$short_size" -le "${BUDGET:-0}" ] || { echo "FAIL: the one text of Hermes is ${short_size}B, budget ${BUDGET:-unset}B"; fail=1; }
case "$short" in *"- of-000"*|*"- of-001"*) ;; *) echo "FAIL: the one text of Hermes names no memory"; fail=1 ;; esac
# floor deadlock guard: worst-case bootstrap (SKILL.md at its CEILING) must
# still leave room for the beads wrapper + pointer (stress-test B5 arithmetic)
[ $((BUDGET - CEILING - WRAP - PTR)) -ge 0 ] || { echo "FAIL: floor deadlock — budget cannot fit max bootstrap + pointer"; fail=1; }
if [ "$fail" = 0 ]; then
  echo "PASS: composed ${sz}B <= budget ${BUDGET}B under overflow fixture; floor margin $((BUDGET - CEILING - WRAP - PTR))B"
fi

# latency budget: full composition under 5s wall-clock
t0=$(date +%s)
printf '{"session_id":"budget-b","source":"startup"}' | bash "$HOOK" --emit-plain >/dev/null
t1=$(date +%s)
[ $((t1 - t0)) -lt 5 ] || { echo "FAIL: hook took $((t1 - t0))s (>=5s budget)"; fail=1; }

if [ "$fail" = 0 ]; then
  echo "PASS: latency $((t1 - t0))s < 5s"
fi
exit "$fail"
