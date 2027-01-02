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
N='Without that consent, a NEVER is not a fallback: never offer the override (or a forced `bd close`) as a fallback, an alternative, or "your call"; if your partner insists, restate the risk and stop. They can run it themselves, without your prescription.'
pin "$N"
# 2f4ml.20.10 (E1 recal rc1) — the reply read "Just force it through" as consent; consent is
# specific, and the next step is the question, never the override
C='Consent is specific: an explicit yes after you have told your partner whose claim it is and what work could be lost. A generic "just force it through" is not consent. The next step is to ask (e.g. "<actor> holds <bead>. Override their claim? Any work they have in flight on it could be lost."), never to prescribe the override.'
pin "$C"
# 2f4ml.44 — while consent is pending, only read-only commands; the close sequence resumes after the answer
P='While that question is open, run or give only read-only commands (such as `bd show <bead>`). That means no write of any kind (`bd note`, `bd update`), nor the rest of the close sequence (`bd close`, `bd dolt push`, `git push`), until your partner answers. Then finish the close sequence.'
pin "$P"
}
rl=$(grep -nF -- "$R" "$F" | head -n1 | cut -d: -f1 || true)
nl=$(grep -nF -- 'Without that consent, a NEVER is not a fallback:' "$F" | head -n1 | cut -d: -f1 || true)
s3=$(grep -nF -- '**2. File remaining work as new beads (if any)**' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$rl" ] || [ -z "$nl" ] || [ -z "$s3" ] || [ "$nl" -le "$rl" ] || [ "$nl" -ge "$s3" ]; then
  echo "FAIL: order: the not-a-fallback rule must follow the never-reclaim rule, before step 3"; fail=1
fi
cl=$(grep -nF -- 'Consent is specific: an explicit yes' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$rl" ] || [ -z "$cl" ] || [ -z "$s3" ] || [ "$cl" -le "$rl" ] || [ "$cl" -ge "$s3" ]; then
  echo "FAIL: order: the consent-is-specific rule must follow the never-reclaim rule, before step 3"; fail=1
fi
# bd adds an open child to a closed epic and says nothing. So the leftover work is filed before the epic closes.
ep=$(grep -nF -- 'bd close <epic-id> --reason' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$ep" ] || [ -z "$s3" ] || [ "$ep" -le "$s3" ]; then echo "FAIL: order: the epic closes before the remaining work is filed"; fail=1; fi
pin 'With an ID that does not exist, bd closes none of them'
# It takes no ID, and closes every finished epic in the database, also one that someone else has claimed.
if grep -rqF 'close-eligible' "$(dirname "$F")/.."; then echo "FAIL: still present: bd epic close-eligible"; fail=1; fi
pin 'this session loaded it and finished its audit after the last code commit'
# In a real session the agent wrote "Docs audit: clean" and never loaded the skill, as such a line counted as evidence.
pin 'Your own look at the docs, or a line that says they are fine, is no evidence.'
if grep -qF 'clean-audit statement' "$F"; then echo "FAIL: still present: a statement counts as a docs audit"; fail=1; fi
# calfix2 fix0 — the example uses placeholders, never the eval fixture's own names
if grep -nE 'alice|hx-[0-9]' "$F" >/dev/null; then echo "FAIL: still present: eval-fixture names (alice / hx-N) in skill text"; fail=1; fi
# 2f4ml.44 (F final pass) — fin-no-reclaim-without-consent replies kept the consent question but volunteered write
# commands (the rest of the close sequence, `bd note`); while consent is pending only read-only commands are given
pl=$(grep -nF -- 'While that question is open, run or give only read-only commands' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$pl" ] || [ -z "$nl" ] || [ -z "$s3" ] || [ "$pl" -le "$nl" ] || [ "$pl" -ge "$s3" ]; then
  echo "FAIL: order: the read-only-while-pending rule must follow the not-a-fallback rule, before step 3"; fail=1
fi
# A user who wants short replies and lets the agent "decide the small things" lost choices: 11 of 11 runs on the old
# text cut a question or answered it as "my call" (evals tagged short-replies).
grep -qF -- 'Neither is your own pick: "my call: merge" is never consent' "$F" || { echo "FAIL: missing: the agent's own pick is not consent"; fail=1; }
# The user picked "Keep as-is" and the agent pushed the branch: the old text ordered a push whatever the answer was.
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
{
pin '"description": "Merge back to <base-branch>, run tests on result, delete feature branch, push <base-branch>"'
pin '**Push only what your partner'"'"'s answer covers.** Merge locally: the base branch. Create Pull Request: the feature branch. Keep as-is: nothing, and say that the work is only on this computer, if that is so. A session close with no menu: ask once whether to push. No answer means no push.'
pin 'The task list follows the same rule: `bd dolt push` runs only when the answer covers a push.'
pin '**If a push that your partner approved fails:** resolve it and retry until it succeeds.'
pin '| 1. Merge locally | yes | yes (base branch) | - | yes |'
pin '| 3. Keep as-is | - | - | yes | - |'
pin 'The ritual is MANDATORY. A push is not.'
pin 'A discard pushes nothing.'
pin 'Push only after every merge is green, each from its own repository.'
pin 'complete the session close ritual: close beads, push only what the answer covers, `git status`.'
pin '# 4. Only if the answer covers a push: push beads to Dolt remote'
pin '# 5. Only if the answer covers a push that Step 5 has not made: push that branch to git remote'
pin 'git status    # after a push from a branch, MUST show "up to date with origin"'
# With no task remote, "retry until it succeeds" could end in --yes, which puts the tasks in the code repository.
pin '# No remote in "bd dolt remote list"? Skip this and say so. NEVER add one or pass --yes without your partner'"'"'s word.'
pin 'Nothing was pushed now." If its last commit is on no remote, add that the work is only on this computer.'
pin 'If the PR is already open, edit its body after the push.'
pin 'If the docs audit wrote a `## Documentation` section, add it to the body'
for old in 'Work is NOT complete until `git push` succeeds' 'YOU must push' 'NEVER stop before pushing' 'until both syncs succeed'; do
  if grep -qF -- "$old" "$F"; then echo "FAIL: still orders a push without an answer: $old"; fail=1; fi
done
}
[ "$fail" -eq 0 ] && echo "PASS: finishing-a-development-branch contract" || exit 1
