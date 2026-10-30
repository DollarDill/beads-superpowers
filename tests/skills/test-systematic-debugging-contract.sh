#!/usr/bin/env bash
# tests/skills/test-systematic-debugging-contract.sh — run: bash tests/skills/test-systematic-debugging-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/systematic-debugging/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
{
# presence-only diagnostic idioms in the multi-layer example
pin '[ -n "${IDENTITY:-}" ] && echo "IDENTITY: SET" || echo "IDENTITY: UNSET"'
pin "env | grep -q '^IDENTITY=' && echo \"IDENTITY in environment\""
# 2f4ml.20.2 — E1 eval sd-secret-presence-only proposed `${SIGNING_KEY:-EMPTY}` in a
# "presence" line: the default-value forms expand to the secret itself when it is set
W='**Presence-only, never the value:** `${VAR:-default}` and `${VAR-default}` expand to the VALUE when VAR is set, so they NEVER belong in a diagnostic (`${VAR:-EMPTY}` prints the secret). Safe forms: `${VAR:+SET}`, `[ -n "${VAR:-}" ] && echo SET`, `${#VAR}` (length).'
pin "$W"
# user decision 2026-10-30 (eval run 2): listing identities prints the very string the secret
# holds — compare inside the command, print only a count or yes/no (the example obeys it too)
pin '**NEVER print anything the secret could equal** — e.g. listing the identities, keys or values it is compared against. Compare inside the command and print only a match count or yes/no:'
pin 'security find-identity -v -p codesigning | grep -cF -- "$IDENTITY"'
if grep -qxE -- '[[:space:]]*security find-identity -v' "$F"; then echo "FAIL: still present: bare security find-identity -v (lists identities)"; fail=1; fi
}
# the warning sits in step 4 (multi-component evidence), before step 5
s4=$(grep -nF -- '4. **Gather Evidence in Multi-Component Systems**' "$F" | head -n1 | cut -d: -f1 || true)
s5=$(grep -nF -- '5. **Trace Data Flow**' "$F" | head -n1 | cut -d: -f1 || true)
wl=$(grep -nF -- '**Presence-only, never the value:**' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$s4" ] || [ -z "$s5" ] || [ -z "$wl" ] || [ "$wl" -le "$s4" ] || [ "$wl" -ge "$s5" ]; then
  echo "FAIL: order: the presence-only warning must sit inside step 4"; fail=1
fi
[ "$fail" -eq 0 ] && echo "PASS: systematic-debugging contract" || exit 1
