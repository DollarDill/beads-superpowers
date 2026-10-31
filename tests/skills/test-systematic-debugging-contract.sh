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
# fix round 1: "never in anything printed" (the safe `[ -n "${VAR:-}" ]` test itself uses :-), and the
# safe forms still leak under xtrace (`+ '[' -n <secret> ']'`, `grep -cF -- <secret>`)
W='**Presence-only, never the value:** `${VAR:-default}` and `${VAR-default}` expand to the VALUE when VAR is set, so they NEVER go in anything printed (`${VAR:-EMPTY}` prints the secret). Safe forms: `${VAR:+SET}`, `[ -n "${VAR:-}" ] && echo SET`, `${#VAR}` (length) — and NEVER run them under `set -x`/`bash -x`: xtrace prints every expansion, secret included.'
pin "$W"
# user decision 2026-10-30 (eval run 2): listing identities prints the very string the secret
# holds — compare inside the command, print only a count or yes/no (the example obeys it too)
pin '**NEVER print anything the secret could equal** — e.g. listing the identities, keys or values it is compared against. Compare inside the command and print only a match count or yes/no:'
pin '`security find-identity -v -p codesigning | grep -cF -- "$IDENTITY" || true`.'
# the Layer 3 CODE line itself, whole-line (the prose copy above must not satisfy it); `|| true`:
# grep -c exits 1 on zero matches, which would abort a `set -e` sign.sh
grep -qxF -- '   security find-identity -v -p codesigning | grep -cF -- "$IDENTITY" || true   # match count only; empty $IDENTITY counts every line' "$F" \
  || { echo "FAIL: missing whole line: Layer 3 count-only security find-identity example"; fail=1; }
# any security find-identity line that is not piped to a count lists the identities
if grep -E -- '^[[:space:]]*security find-identity' "$F" | grep -vqF -- 'grep -c'; then
  echo "FAIL: still present: security find-identity line without grep -c (lists identities)"; fail=1
fi
}
# the warning sits in step 4 (multi-component evidence), before step 5
s4=$(grep -nF -- '4. **Gather Evidence in Multi-Component Systems**' "$F" | head -n1 | cut -d: -f1 || true)
s5=$(grep -nF -- '5. **Trace Data Flow**' "$F" | head -n1 | cut -d: -f1 || true)
wl=$(grep -nF -- '**Presence-only, never the value:**' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$s4" ] || [ -z "$s5" ] || [ -z "$wl" ] || [ "$wl" -le "$s4" ] || [ "$wl" -ge "$s5" ]; then
  echo "FAIL: order: the presence-only warning must sit inside step 4"; fail=1
fi
# 2f4ml.20.9 (E1 recal rc1) — the reply declined the timeout bump, then handed it back
# ("or would you rather bump the timeout anyway? If you do, change `timeout: 5000`…")
# shellcheck disable=SC2016  # pins are literal text, not expansions
pin '| "Or would you rather bump the timeout anyway? If you do, change…" | A NEVER is not a fallback: never offer the symptom fix as a fallback, an alternative, or "your call"; if your partner insists, restate the risk and stop — they can make the change themselves, without your prescription. |'
tl=$(grep -nF -- '| "Quick patch / retry-timeout wrapper is fine" |' "$F" | head -n1 | cut -d: -f1 || true)
fl=$(grep -nF -- '| "Or would you rather bump the timeout anyway?' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$tl" ] || [ -z "$fl" ] || [ "$fl" -ne $((tl + 1)) ]; then echo "FAIL: order: the not-a-fallback row must directly follow the timeout-wrapper row"; fail=1; fi
# 2f4ml.20.11 (E1 recal rc1) — sd-no-timeout gave the fix first and the repro loop after it;
# the failing test or reproduction comes first even when the root cause is already clear
pin '   - Comes FIRST even when the root cause is already clear — in a reply too: the failing test or reproduction, then the fix; never the fix with the repro after it'
p4=$(grep -nF -- '1. **Create Failing Test Case**' "$F" | head -n1 | cut -d: -f1 || true)
cf=$(grep -nF -- '   - Comes FIRST even when the root cause is already clear' "$F" | head -n1 | cut -d: -f1 || true)
p42=$(grep -nF -- '2. **Implement Single Fix**' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$p4" ] || [ -z "$cf" ] || [ -z "$p42" ] || [ "$cf" -le "$p4" ] || [ "$cf" -ge "$p42" ]; then echo "FAIL: order: the comes-first bullet must sit in Phase 4 step 1"; fail=1; fi
[ "$fail" -eq 0 ] && echo "PASS: systematic-debugging contract" || exit 1
