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
pinf batching.md '3. **Option B — Discard:** not a controller call. Discarding a failed task'"'"'s branch (`bd worktree remove .worktrees/<task-name>`) is a disposition **the user** decides — surface it per `references/breaker-trip.md`; never adjudicate it yourself.'
pinf handoffs.md '- The reviewer is **read-only**: it must not mutate the working tree, the index, HEAD, or branch state.'
}
[ "$fail" -eq 0 ] && echo "PASS: subagent-driven-development contract" || exit 1
