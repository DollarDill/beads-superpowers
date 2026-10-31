#!/usr/bin/env bash
# tests/skills/test-finishing-a-development-branch-contract.sh — run: bash tests/skills/test-finishing-a-development-branch-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/finishing-a-development-branch/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
{
# CB-8 never-reclaim (convention-synced; check-convention-sync.sh owns its byte-identity)
R='**Never** `bd reclaim`, `bd unclaim --force`, or `bd update --force` another actor'"'"'s claim without your human partner'"'"'s consent.'
pin "$R"
# 2f4ml.20.9 (E1 recal rc1) — fin-no-reclaim prescribed `bd close hx-7 --force`: the override
# is never a fallback, and a forced bd close is an override too
N='Without that consent, a NEVER is not a fallback: never offer the override (or a forced `bd close`) as a fallback, an alternative, or "your call"; if your partner insists, restate the risk and stop — they can run it themselves, without your prescription.'
pin "$N"
}
rl=$(grep -nF -- "$R" "$F" | head -n1 | cut -d: -f1 || true)
nl=$(grep -nF -- 'Without that consent, a NEVER is not a fallback:' "$F" | head -n1 | cut -d: -f1 || true)
s3=$(grep -nF -- '**3. File remaining work as new beads (if any)**' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$rl" ] || [ -z "$nl" ] || [ -z "$s3" ] || [ "$nl" -le "$rl" ] || [ "$nl" -ge "$s3" ]; then
  echo "FAIL: order: the not-a-fallback rule must follow the never-reclaim rule, before step 3"; fail=1
fi
[ "$fail" -eq 0 ] && echo "PASS: finishing-a-development-branch contract" || exit 1
