#!/usr/bin/env bash
# tests/skills/test-subagent-driven-development-contract.sh — run: bash tests/skills/test-subagent-driven-development-contract.sh
# Content pins for the safety sentences B's compaction split moved into references/ (final B review
# minor 4, beads-superpowers-2f4ml.13.2): each could otherwise be deleted with every guard green.
set -euo pipefail
R="$(cd "$(dirname "$0")/../.." && pwd)/skills/subagent-driven-development/references"
fail=0
pinf() { grep -qF -- "$2" "$R/$1" || { echo "FAIL: missing in $1: $2"; fail=1; }; }
# shellcheck disable=SC2016  # pins are literal skill text, not expansions
{
pinf final-review.md '**Rulings I made.** Before you delete anything, collect **every** ledger line containing'
pinf final-review.md 'location and what it costs if wrong. The list is exhaustive: if the ledger holds a ruling, the'
pinf final-review.md '**Teardown:** remove the plan'"'"'s workspace once the final review is clean **and**'
pinf final-review.md 'each task'"'"'s outcome and any implementer-raised concerns are recorded in beads,'
pinf final-review.md '**and** the "Rulings I made" list has been delivered.'
pinf batching.md '3. **Option B: Discard.** Not a controller call. Discarding a failed task'"'"'s branch (`bd worktree remove .worktrees/<task-name>`) is a disposition **the user** decides: surface it per `references/breaker-trip.md`; never adjudicate it yourself.'
pinf handoffs.md '- The reviewer is **read-only**: it must not mutate the working tree, the index, HEAD, or branch state.'
}
# Owner, 2026-12-28: the reviewer of each task is picked as superpowers does, and the last review keeps the strongest model
grep -qF 'choose the model with the same judgment, scaled to the' "$(dirname "$0")/../../skills/subagent-driven-development/SKILL.md" || { echo "FAIL: the model for a task review is not scaled to the change"; fail=1; }
grep -qF 'The final whole-branch review is one of these' "$(dirname "$0")/../../skills/subagent-driven-development/SKILL.md" || { echo "FAIL: the last review lost the most capable model"; fail=1; }
# bd ready hides a blocked task and a claimed one, so an empty answer never means that all tasks are done
SK="$(dirname "$0")/../../skills/subagent-driven-development"
if grep -rqF -e 'returns no results for the epic, all tasks are complete' -e 'All done →' "$SK"; then echo "FAIL: an empty bd ready counts as done"; fail=1; fi
# a task that the breaker blocked waits for the user, so the chart needs a way to stop
[ "$(grep -cF 'or stop and surface it' "$SK/references/batching.md")" -ge 2 ] || { echo "FAIL: the parallel chart has no way to stop at a blocked task"; fail=1; }
[ "$(grep -cF -- '--status open,in_progress,blocked,deferred' "$SK/SKILL.md")" -ge 2 ] || { echo "FAIL: the remaining work is not read from the list of every open status"; fail=1; }
[ "$fail" -eq 0 ] && echo "PASS: subagent-driven-development contract" || exit 1
