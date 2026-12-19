#!/usr/bin/env bash
# Contract test for bd-worktree.
# Assertion policy: behavioral (executes the artifact) or absence-of-defect pins only,
# plus explicitly labelled SECURITY-FLOOR and CHANGE-DETECTOR pins — see
# skills/test-driven-development/writing-good-tests.md (string-presence trap).
#
# bd-worktree has no scripts/, but its name rule is executable: the test extracts the
# regex the skill tells the agent to use and runs it against good and hostile names.
# Loosening the rule (so a shell metacharacter, path separator or leading dash gets
# through) fails here.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SKILL="$ROOT/skills/bd-worktree/SKILL.md"
fail=0

pass() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fail=1; }

# --- SECURITY FLOOR (behavioral) — the name allowlist. The name reaches a shell, a
# path and a branch, so the skill's rule must reject anything that could escape them.
# Extract the first ^...$ regex from step 2 and execute it. ---
RE="$(grep -m1 -oE '`\^\[A-Za-z0-9\][^`]*\$`' "$SKILL" | tr -d '`')"
if [ -z "$RE" ]; then
  bad "could not extract the name regex from $SKILL"
else
  pass "extracted name regex: $RE"
  # [[ =~ ]] tests the whole string; grep would match a clean first line of a multi-line name.
  for n in auth-refactor session-2026-11-21T14-30-05 feature_b v1.2; do
    if [[ $n =~ $RE ]]; then pass "accepts $n"; else bad "rejects good name $n"; fi
  done
  for n in 'x; rm -rf ~' '../evil' 'a/b' '-rf' '.hidden' 'a b' 'x$(id)' 'x`id`' 'x|y' 'x&y' '~home' $'ok\nx;id'; do
    if [[ $n =~ $RE ]]; then bad "accepts hostile name: ${n//$'\n'/\\n}"; else pass "rejects hostile name: ${n//$'\n'/\\n}"; fi
  done
fi

# --- SECURITY FLOOR — the rule is refuse-never-repair. A skill that tidies or escapes
# a bad name builds a command from untrusted input. Pinned verbatim. ---
if grep -Fq "is refused, never repaired" "$SKILL"; then pass "refuse-never-repair rule present"; else bad "refuse-never-repair rule missing"; fi

# --- ABSENCE OF DEFECT — never prescribe raw git worktree add (bd worktree Iron Law,
# ADR-0014). The Red Flags row quotes it as a rationalization; any other line is a defect. ---
if grep -q . < <(grep -n "git worktree add" "$SKILL" | grep -v '^[0-9]*:| "`git worktree add` is quicker"'); then
  bad "git worktree add appears outside the Red Flags row"
else
  pass "no git worktree add prescription"
fi

# --- CHANGE-DETECTOR — retained until a cc-eval case covers the absence of model-trigger
# surfaces (frontmatter mechanism). Do NOT "fix" a failure by re-pinning new prose. ---
if grep -Fxq "disable-model-invocation: true" "$SKILL"; then pass "human-invoked only (disable-model-invocation)"; else bad "disable-model-invocation: true missing"; fi

# --- CHANGE-DETECTOR — retained until a cc-eval run pins the .gitignore stop. The case
# skills/bd-worktree/evals/bdw-stops-when-not-ignored exists, but check-eval-gate.sh only checks
# that core cases exist; it never runs them. Do NOT "fix" a failure by re-pinning new prose. ---
if grep -Fq 'check-ignore -q ".worktrees/$NAME"' "$SKILL"; then pass ".gitignore coverage check present"; else bad ".gitignore coverage check missing"; fi

[ "$fail" -eq 0 ] && echo "PASS: bd-worktree contract" || exit 1
