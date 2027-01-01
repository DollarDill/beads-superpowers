#!/usr/bin/env bash
# tests/skills/test-document-release-contract.sh: run with bash tests/skills/test-document-release-contract.sh
set -euo pipefail
F="$(cd "$(dirname "$0")/../.." && pwd)/skills/document-release/SKILL.md"
fail=0
# The docs audit runs before the user chooses how to finish, so a push here comes before the answer.
STEP9="$(awk '/^### Step 9:/{on=1; print; next} /^## /{on=0} on' "$F")"
grep -qxF -- "3. Do not push. The skill that finishes the branch does that, after your partner's answer." <<<"$STEP9" || { echo "FAIL: Step 9 does not leave the push to the skill that finishes the branch"; fail=1; }
if grep -qE -- '^[0-9]+\. Push|is pushed, the health summary' <<<"$STEP9"; then echo "FAIL: Step 9 still asks for a push"; fail=1; fi
[ "$fail" -eq 0 ] && echo "PASS: document-release contract" || exit 1
