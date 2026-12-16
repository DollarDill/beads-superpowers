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
# 2f4ml.20.2 — an eval proposed `${SIGNING_KEY:-EMPTY}` as a presence line (default forms expand to the value);
# fix round 1: safe forms still leak under xtrace (`+ '[' -n <secret> ']'`, `grep -cF -- <secret>`).
# wbjw1.7 — at claude 2.1.346, 4 of 18 fired runs wrote the SET/UNSET :+/:- pairing, then retracted it
# (the old text taught by a printing counter-example): safe forms only, no counter-example, no retract
W='**Presence-only, never the value:** a printed diagnostic uses only `[ -n "${VAR:-}" ] && echo SET || echo UNSET`, `${#VAR}` (length) or `env | grep -q '\''^VAR='\''`. Write ONLY those forms — never a line that would print the value, not even as a counter-example you then correct: a retracted line is still a line you proposed. Nothing else about the value either: no whitespace, newline or CR check, no prefix, suffix, hash or character-class test — each reveals part of the secret. `${VAR:+SET}` has no UNSET branch, and a `:-`/`-` fallback expands to the VALUE when VAR is set, so pairing them prints the secret — for SET/UNSET use the `[ -n ]` test. NEVER run any of these under `set -x`/`bash -x`: xtrace prints every expansion, secret included.'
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
# wbjw1.11 — 6/40 sd-secret-presence-only runs explored before loading the skill: a CI failure and a request for
# diagnostic lines matched neither "bug, test failure" nor "before proposing fixes", so the trigger names CI/build failures
grep -qxF -- 'description: Use when encountering any bug, test failure (including flaky tests), CI or build failure, or unexpected behavior, before proposing fixes — including a quick timeout or retry bump' "$F" \
  || { echo "FAIL: description does not name CI/build failures in the trigger"; fail=1; }
# wbjw1.7 — no printing counter-example anywhere: a `:-`/`-` fallback with a non-empty default, or the :+/:- pairing
# shellcheck disable=SC2016  # literal patterns, not expansions
if grep -nE -- '\$\{[A-Za-z_][A-Za-z0-9_]*:?-[^}]|:\+SET\}\$\{' "$F"; then
  echo "FAIL: present: a value-printing fallback form (\${VAR:-x}, \${VAR-x} or the :+SET/:- pairing)"; fail=1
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
# beads-superpowers-mixt8 (E T11 calib R1) — "three test files fail for unrelated reasons" routed here and
# was investigated serially: dpa never fired. Two or more independent failures hand off to dpa, one
# agent per failure, each still under Phase 1; related failures stay together, here
H='**Two or more independent failures? Decide before reading any code.** When your partner says the failures are unrelated, or the failure output names separate files or subsystems, invoke the Skill tool for beads-superpowers:dispatching-parallel-agents now, then dispatch one agent per failure, following its pattern — read only the failure output, enough to confirm they share nothing. Tell each agent to follow beads-superpowers:systematic-debugging, all four phases — root cause before any fix, a failing test before any change; its goal is the root cause, not just green tests. No subagent tool → investigate each in turn, here. Related failures (one fix might fix the others, shared state) are investigated together, here.'
pin "$H"
pin '**Hands off to:** **dispatching-parallel-agents** — two or more independent failures, one agent per failure.'
# fix round 1 — a dispatched agent never loaded this skill ("this skill's Phase 1" meant nothing to it) and
# dpa's default goal is "make these tests pass": the handoff names the skill and all four phases
if grep -qF -- "tell each agent to follow this skill's Phase 1" "$F"; then echo "FAIL: present: handoff names 'this skill's Phase 1' instead of the skill"; fail=1; fi
# the receiving side lists this skill as an invoker, matching the Hands-off-to line
D="$(dirname "$F")/../dispatching-parallel-agents/SKILL.md"
grep -qxF -- '- **systematic-debugging** — two or more independent failures, one agent per failure.' "$D" \
  || { echo "FAIL: dispatching-parallel-agents Invoked-by lacks the systematic-debugging line"; fail=1; }
# iteration 2 — recal i1: the agent loaded this skill, read all six source/test files, and only then judged
# the failures independent; the dispatch decision comes before any code is read
if grep -qF -- 'When they sit in different subsystems or files and share no state, investigate them in parallel' "$F"; then echo "FAIL: present: handoff that leaves the independence judgement until after investigation"; fail=1; fi
# iteration 3 — recal i2: the agent dispatched three agents itself but never loaded dpa (dpa-fired FAIL)
if grep -qF -- 'dispatch now via beads-superpowers:dispatching-parallel-agents' "$F"; then echo "FAIL: present: handoff that dispatches without invoking the dpa skill"; fail=1; fi
# the handoff sits between "The Four Phases" heading and Phase 1, so it is read before investigation starts
fp=$(grep -nxF -- '## The Four Phases' "$F" | head -n1 | cut -d: -f1 || true)
hl=$(grep -nF -- '**Two or more independent failures? Decide before reading any code.**' "$F" | head -n1 | cut -d: -f1 || true)
p1=$(grep -nxF -- '### Phase 1: Root Cause Investigation' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$fp" ] || [ -z "$hl" ] || [ -z "$p1" ] || [ "$hl" -le "$fp" ] || [ "$hl" -ge "$p1" ]; then echo "FAIL: order: the independent-failures handoff must sit between ## The Four Phases and ### Phase 1"; fail=1; fi
[ "$fail" -eq 0 ] && echo "PASS: systematic-debugging contract" || exit 1
