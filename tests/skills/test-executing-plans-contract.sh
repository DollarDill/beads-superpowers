#!/usr/bin/env bash
# tests/skills/test-executing-plans-contract.sh — run: bash tests/skills/test-executing-plans-contract.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; F="$ROOT/skills/executing-plans/SKILL.md"; S="$ROOT/skills/subagent-driven-development/SKILL.md"
fail=0
pin() { grep -qF -- "$1" "$F" || { echo "FAIL: missing: $1"; fail=1; }; }
absent() { if grep -qF -- "$1" "$F"; then echo "FAIL: present: $1"; fail=1; fi; }
# absence-of-defect — upstream's markdown ledger/scripts are not ported
absent 'progress.md'; absent 'task-start'; absent 'task-done'
# security-floor
pin 'is NEVER rulable and never parkable'
# security-floor — re-grading by effect never lowers a security finding
pin '**Re-grading never lowers a security finding:** it stays Critical, enters the fix pass, gets the scoped re-review, and is never deferred or ruled.'
# security-floor — the no-subagent path cannot re-review a Critical/security fix
pin 'A Critical or security fix needs a fresh-context re-review this path cannot provide: it escalates to your human partner before merge.'
# never drop a task — resume finds the interrupted task and the epic; Final Review waits for every child
pin 'bd list --parent <epic-id> --status in_progress'
# shellcheck disable=SC2016  # backticks are literal pinned skill text, not command substitution
pin 'Then `bd ready --parent <epic-id>` is the remaining work'
# shellcheck disable=SC2016  # backticks are literal pinned skill text, not command substitution
pin 'Final Review starts only when `bd list --parent <epic-id> --status open,in_progress,blocked,deferred` lists no children'
# absence-of-defect — bd epic status ignores the id (prints every epic), so it cannot gate one epic
absent 'bd epic status <epic-id>'
pin 'bd list -t epic --status open --desc-contains "Plan: <plan file path>"'
absent 'bd search "<plan basename>"'
absent 'The stops above are the only reasons to stop.'
if grep -qF -- 'Rule on each conflict a row surfaces' "$ROOT/skills/executing-plans/references/preflight.md"; then echo "FAIL: present in preflight.md: Rule on each conflict a row surfaces"; fail=1; fi
# the same defect must not return to SKILL.md either (final B review minor 3, 2f4ml.13.2)
absent 'Rule on each conflict a row surfaces'
# the inline gist names every sensitive area writing-plans' handoff names (final B review minor 2)
pin 'prefer subagents for long plans or ones touching auth, secrets, permissions, input validation or data deletion.'
# CHANGE-DETECTOR (convert: plugin-eval executing-plans case, s9xyx)
pin 'Do not pause to check in between tasks'
pin 'complete (commits <base7>..<head7>, tests: <cmd>'
pin 'rulings: <n>'
pin 'the third ruling in one run'
pin 'Plan: <plan file path>'
pin 'task-<N>-tests.log'
pin '### Declined to judge'
pin 'Rulings I made'
pin 'Deferred minors'
pin 'Fixes applied'
pin 'bd ready --parent <epic-id> --claim'
pin '## Red Flags'
pin 'most capable'
pin 'Final: Ruling: <behavior set aside>; settled by <spec §>; <effect on a reasonable person>; <cost if wrong>'
# CHANGE-DETECTOR (convert: plugin-eval executing-plans case, s9xyx) — the ruling budget counts task-loop rulings only; Final: rulings are listed exhaustively and still escalate without a spec §
pin 'The budget counts task-loop rulings only'
pin 'rulings from the final review do not count toward it'
pin 'with no citable spec § still escalates'
# absence-of-defect — the MERGE_BASE example must not assume main (work integrates on a target branch such as dev)
absent 'git merge-base main HEAD'
pin 'git merge-base <target-branch> HEAD'
# absence-of-defect — no sibling skill or doc may describe the per-task/batch cadence executing-plans no longer has
for stale in "$ROOT/skills/requesting-code-review/SKILL.md|review after each task or at natural checkpoints" \
             "$ROOT/README.md|executes in batches with human checkpoints" \
             "$ROOT/README.md|Batch plan execution in a single session with checkpoints" \
             "$ROOT/AGENTS.md|Batch execution in single session"; do
  if grep -qF -- "${stale#*|}" "${stale%%|*}"; then echo "FAIL: stale executing-plans description in ${stale%%|*}: ${stale#*|}"; fail=1; fi
done
# CHANGE-DETECTOR (convert: plugin-eval executing-plans case, s9xyx) — requesting-code-review states the real cadence
grep -qF -- '**executing-plans:** one whole-branch review after the last task (most capable tier)' "$ROOT/skills/requesting-code-review/SKILL.md" || { echo "FAIL: requesting-code-review lacks the executing-plans cadence line"; fail=1; }
# CB-7 ruling-format block byte-identical with SDD (three physical lines)
if ! diff -q <(grep -A2 -F '**Every ruling cites its authority**' "$S") <(grep -A2 -F '**Every ruling cites its authority**' "$F") >/dev/null; then echo "FAIL: CB-7 ruling block diverges from SDD"; fail=1; fi
# upstream v6.4.1 parity — passages never adopted at the original port, restored by user ruling (0.17.0 quality gate, beads-superpowers-cxwy4)
pin "Another plan's directory is never yours to read or write."
pin 'Sibling directories belong to other plans; leave them alone.'
pin 'a test that passes before the implementation exists is a finding about the test.'
pin 'does not exempt you from reading it.'
grep -qF -- "Each task's own text is checked when you read its brief, not here." "$ROOT/skills/executing-plans/references/preflight.md" || { echo "FAIL: preflight.md lacks the per-task-text sentence"; fail=1; }
pin 'the reviewer checks each deliberately'
pin '## Example Workflow'
# moved step-scoped text lives in references/ - one pin per pointer line
# shellcheck disable=SC2016  # backticks are literal pinned skill text, not command substitution
pin 'Read `references/example-workflow.md` (in this skill'"'"'s directory) before your first task**'
# shellcheck disable=SC2016  # backticks are literal pinned skill text, not command substitution
pin 'Read `references/when-to-use.md` (in this skill'"'"'s directory) before choosing inline execution**'
# shellcheck disable=SC2016  # backticks are literal pinned skill text, not command substitution
pin 'Read `references/ledger-setup.md` (in this skill'"'"'s directory) before creating a fresh ledger**: one file and one `bd create --graph` make the epic, every task and their order'
# shellcheck disable=SC2016  # backticks are literal pinned skill text, not command substitution
pin 'Read `references/preflight.md` (in this skill'"'"'s directory) before the pre-flight scan**'
# beads-superpowers-2f4ml.20.21 — with no shell, 4/6 runs read plan + spec and stopped, never reaching the
# preflight Read at its own Setup step 6; the directive rides step 5's list item (a continuation line, the
# form test-skill-references.sh C5 requires), right after the plan/spec read — no separate step carries it
s5=$(awk '/^5\. Read the plan once/{f=1;print;next} f&&(/^$/||/^[0-9]+\. /||/^#/){exit} f{print}' "$F")
# shellcheck disable=SC2016  # backticks are literal pinned skill text, not command substitution
case "$s5" in *'**Read `references/preflight.md` (in this skill'"'"'s directory)'*) ;; *) echo "FAIL: the preflight Read directive is not in Setup step 5 with the plan/spec read"; fail=1 ;; esac
pf_all=$(grep -cF -- 'references/preflight.md' "$F" || true)
pf_s5=$(printf '%s\n' "$s5" | grep -cF -- 'references/preflight.md' || true)
[ "$pf_all" -eq "$pf_s5" ] || { echo "FAIL: a line outside Setup step 5 carries references/preflight.md"; fail=1; }
# guardrail floor: Red Flags table has at least 12 rows
rows=$(awk '/^## Red Flags/{f=1;next} f&&/^## /{f=0} f&&/^\|/{c++} END{print c+0}' "$F")
[ "$rows" -ge 14 ] || { echo "FAIL: Red Flags table has $rows lines (< header+separator+12 rows)"; fail=1; }
# no model names (tiers only)
if grep -qiE 'sonnet|opus|haiku|gpt-|claude-' "$F"; then echo "FAIL: model name in skill"; fail=1; fi
# beads-superpowers-mixt8 (E T11 calib R1) — with no shell the agent skipped "the bead, worktree and commit
# steps" and never loaded TDD (it sat at Setup step 5, after them); the load is Setup step 1 and holds even
# with no shell to run those steps
# In four real sessions, each skill that the text orders as a step started, and each one that it only mentions never did.
# So these three are orders too: what to invoke, and before which action.
pin 'invoke the Skill tool for beads-superpowers:using-git-worktrees before your first edit, also when you are on a branch already'
pin 'invoke the Skill tool for beads-superpowers:verification-before-completion before the first `bd close` of this run'
pin 'Invoke the Skill tool for beads-superpowers:systematic-debugging before you change anything'
pin 'invoke the Skill tool for beads-superpowers:receiving-code-review before you change code'
pin "Already in this plan's worktree? Stay there, and do not ask."
pin '**Is there a Critical or Important finding, by its grade or yours?**'
pin '1. **REQUIRED SUB-SKILL:** invoke the Skill tool for beads-superpowers:test-driven-development before any other tool call.'
# iteration 2 — recal i1 grant run: "TDD order: the test goes first." then Write test, Write src, no Skill call
pin '| "I know TDD, I'"'"'ll write the test first myself" | Load the skill: any file written before that Skill call is the failure. |'
st=$(grep -nxF -- '## Setup' "$F" | head -n1 | cut -d: -f1 || true)
first=$(awk -v s="${st:-0}" 'NR>s && /^[0-9]+\. /{print NR; exit}' "$F")
tdd=$(grep -nF -- '**REQUIRED SUB-SKILL:** invoke the Skill tool for beads-superpowers:test-driven-development' "$F" | head -n1 | cut -d: -f1 || true)
wt=$(grep -nF -- 'invoke the Skill tool for beads-superpowers:using-git-worktrees' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$st" ] || [ -z "$tdd" ] || [ -z "$wt" ] || [ "$first" != "$tdd" ] || [ "$tdd" -ge "$wt" ]; then echo "FAIL: order: the TDD load must be the first Setup step, ahead of the worktree step"; fail=1; fi
# fix round 1 — the worked example models the same order: TDD loaded before the setup steps
EW="$ROOT/skills/executing-plans/references/example-workflow.md"
el=$(grep -nxF -- '[test-driven-development loaded]' "$EW" | head -n1 | cut -d: -f1 || true)
rl=$(grep -nxF -- '[Read plan once; spec read]' "$EW" | head -n1 | cut -d: -f1 || true)
ll=$(grep -nF -- '[No open epic anchored' "$EW" | head -n1 | cut -d: -f1 || true)
if [ -z "$rl" ] || [ -z "$ll" ] || [ "$rl" -le "$ll" ]; then echo "FAIL: order: example-workflow.md must show the plan read after the ledger step (Setup step 5)"; fail=1; fi
sl=$(grep -nF -- '[Setup: ' "$EW" | head -n1 | cut -d: -f1 || true)
if [ -z "$el" ] || [ -z "$sl" ] || [ "$el" -ge "$sl" ]; then echo "FAIL: order: example-workflow.md must show TDD loaded before [Setup: …]"; fail=1; fi
# the worked example shows each ordered skill at its moment: an example that leaves one out teaches the agent to leave it out
before() {  # before <line that loads a skill> <line that it must come before>
  local a b
  a=$(grep -nF -- "$1" "$EW" | head -n1 | cut -d: -f1 || true); b=$(grep -nF -- "$2" "$EW" | head -n1 | cut -d: -f1 || true)
  if [ -z "$a" ] || [ -z "$b" ] || [ "$a" -ge "$b" ]; then echo "FAIL: order: example-workflow.md must show '$1' before '$2'"; fail=1; fi
}
before '[using-git-worktrees loaded' '[Setup: '
before '[verification-before-completion loaded' 'bd close: complete'
before '[receiving-code-review loaded' '[Fix pass: '
if grep -qF -- '[Read plan once; spec read; test-driven-development loaded]' "$EW"; then echo "FAIL: present in example-workflow.md: old TDD-last setup order"; fail=1; fi
[ "$fail" -eq 0 ] && echo "PASS: executing-plans contract" || exit 1
