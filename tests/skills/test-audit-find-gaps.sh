#!/usr/bin/env bash
# test-audit-find-gaps.sh: the audit skill's find-gaps.py names a planted gap,
# stays silent on text that we only reworded, and refuses an empty or wrong folder.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TOOL="$ROOT/.claude/skills/auditing-upstream-drift/scripts/find-gaps.py"
fail=0
TMP=$(mktemp -d) || exit 1
cleanup() {
  rm -f "$TMP/up/alpha/SKILL.md" "$TMP/up/beta/SKILL.md" "$TMP/our/alpha/SKILL.md"
  rmdir "$TMP/up/alpha" "$TMP/up/beta" "$TMP/our/alpha" "$TMP/up" "$TMP/our" "$TMP/empty" "$TMP"
}
trap cleanup EXIT
mkdir -p "$TMP/up/alpha" "$TMP/up/beta" "$TMP/our/alpha" "$TMP/empty"

ok() { # name | status (0 passes) | detail
  if [ "$2" = 0 ]; then echo "PASS: $1"; else echo "FAIL: $1"; echo "  $3"; fail=1; fi
}
has() { if [[ "$out" == *"$1"* ]]; then echo 0; else echo 1; fi; }
lacks() { if [[ "$out" == *"$1"* ]]; then echo 1; else echo 0; fi; }
refused() { if python3 -I "$TOOL" "$@" >/dev/null 2>&1; then echo 1; else echo 0; fi; }

cat >"$TMP/up/alpha/SKILL.md" <<'MD'
Confirm the deployment region before you rotate the signing certificate.

Never delete the staging bucket while a migration writes to it.
MD
echo "Write the quarterly newsletter with three customer interviews." >"$TMP/up/beta/SKILL.md"
cat >"$TMP/our/alpha/SKILL.md" <<'MD'
Before the signing certificate is rotated, the deployment region must be confirmed.

Read the plan and claim the next task before any other work starts.
MD

out=$(python3 -I "$TOOL" "$TMP/up" "$TMP/our" 2>&1)
ok "exits 0" "$?" "$out"
ok "names the planted gap" "$(has 'staging bucket')" "$out"
ok "silent on text that we reworded" "$(lacks 'rotate the signing')" "$out"
ok "names a skill that we do not ship" "$(has 'beta: we do not ship this skill')" "$out"
ok "counts what it read" "$(has '2 upstream sentences read, 1 with no close match')" "$out"
ok "refuses a folder with no skills" "$(refused "$TMP/up" "$TMP/empty")" ""
ok "refuses an unknown skill name" "$(refused "$TMP/up" "$TMP/our" nosuch)" ""
exit "$fail"
