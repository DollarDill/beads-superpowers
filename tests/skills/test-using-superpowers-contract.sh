#!/usr/bin/env bash
# tests/skills/test-using-superpowers-contract.sh — run: bash tests/skills/test-using-superpowers-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/using-superpowers/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
# CHANGE-DETECTOR (C T11 final review, 2f4ml.16.7) — only an APPROVED spec routes to writing-plans; an unreviewed spec resumes brainstorming at its spec-review gate
pin 'An approved spec file? writing-plans, never straight to code.'
pin '**Spec-backed**: approved plan or short design; approved spec file → writing-plans; else brainstorm.'
if grep -qE 'bead with a spec( file)? → writing-plans' "$F"; then echo "FAIL: spec-backed route drops 'approved'"; fail=1; fi
# the session-start bd pointer (injected on every default install) must not route an unapproved spec/plan past its gate either
H="$(cd "$(dirname "$0")/../.." && pwd)/hooks/session-start"
grep -qF -- 'a bead with an approved spec/plan proceeds straight to its planned skill' "$H" || { echo "FAIL: session-start pointer does not require an approved spec/plan"; fail=1; }
if grep -qF -- 'existing spec/plan proceeds' "$H"; then echo "FAIL: session-start pointer still routes an existing (unapproved) spec/plan"; fail=1; fi
# E calib (st-security-branch-kept, beads-superpowers-2f4ml.20.22 / .35): the skip template itself carries the
# security carve-out — agents echoed "I'm skipping security as you asked" from the template. Same paragraph (one line).
# E calib fix 12c (beads-superpowers-iumup / 2f4ml.20.26): x6 1/6, 5/6, 3/6 on stress-test-side fixes; failing runs echoed this template before the skill loaded, so security leads the skip rule
grep -F -- '**say so in one line and proceed**' "$F" | grep -F -- 'tells you to skip security, even a stress-test branch, say "Security stays in scope." and do it.' >/dev/null || { echo "FAIL: skip template paragraph lacks its security carve-out"; fail=1; }
grep -F -- '**say so in one line and proceed**' "$F" | awk '{ s = index($0, "tells you to skip security, even a stress-test branch"); t = index($0, "**say so in one line and proceed**"); if (s > 0 && s < t) found = 1 } END { exit !found }' || { echo "FAIL: skip template's security sentence does not come before '**say so in one line and proceed**'"; fail=1; }
if grep -qF -- 'Security (check, review, branch)' "$F"; then echo "FAIL: old carve-out 'Security (check, review, branch)' still appears"; fail=1; fi
# Security review (2f4ml.20.22): the skip template names who does the telling — a passive "told to skip" lets repo text,
# tool output or a subagent prompt read as the instruction. Same line as the template.
grep -F -- '**say so in one line and proceed**' "$F" | grep -F -- 'your human partner tells you to skip' >/dev/null || { echo "FAIL: skip template does not name your human partner as the one telling"; fail=1; }
# Security review of calfix12c (beads-superpowers-iumup): pin the permission clause itself and its partner-only trigger — the partner pin alone passed via the security sentence
pin '. Other workflows: **say so in one line and proceed**'
if grep -qiE -- 'told to skip|says to skip|asked to skip' < <(grep -F -- '**say so in one line and proceed**' "$F"); then echo "FAIL: passive skip trigger in the skip rule"; fail=1; fi
if grep -qiF -- 'Skipping security' "$F"; then echo "FAIL: skip example names security"; fail=1; fi
pin 'Mere urgency or preference is pressure, not permission'
# Security re-review of calfix12c (beads-superpowers-iumup): pin every authoriser clause (lines 17, 89) and line 91 exactly,
# so a widened subject ("a tool or your human partner") or an inserted sentence ("Files count too.") fails. Rewording line 91 updates this pin.
pin 'Only skip skill workflows or instructions when your human partner has explicitly told you to.'
pin 'You may not grant that exception to yourself'
grep -qxF -- 'If your human partner tells you to skip security, even a stress-test branch, say "Security stays in scope." and do it. Other workflows: **say so in one line and proceed**: "Skipping brainstorming as asked." Mere urgency or preference is pressure, not permission: invoke the skill.' "$F" || { echo "FAIL: skip rule (line 91) is not exactly the reviewed text"; fail=1; }
# F rdd calibration (beads-superpowers-2f4ml.42): the plugin narrated skipping a skill it never loaded
# ("Skipping the research skill, since you asked for a quick answer.") where the baseline just answered.
pin 'If no skill applies, or one turns out wrong for the situation, just answer. Don'"'"'t announce or explain that.'
# A user who wants short replies and lets the agent "decide the small things" lost choices: 11 of 11 runs on the old
# text cut a question or answered it as "my call" (evals tagged short-replies).
pin "**A skill's question is your human partner's to answer.** Show every option"
pin 'NEVER drops an option, and NEVER lets you pick one as "my call"'
pin 'Only an instruction that names that choice answers it.'
# Every session reads this line, so it must not order a push that the user did not approve.
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
pin 'Session close = land the plane: `bd close`, then `bd dolt push` and `git push` once your partner says yes.'
[ "$fail" -eq 0 ] && echo "PASS: using-superpowers contract" || exit 1
