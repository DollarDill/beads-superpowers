#!/usr/bin/env bash
# tests/manifests/test-agent-guides.sh: the calls in an agent's guide are calls that it accepts
# Run: bash tests/manifests/test-agent-guides.sh
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
fails=0
fail() { echo "FAIL: $1"; fails=$((fails + 1)); }
R=skills/using-superpowers/references

# Hermes (hermes-agent f1e2b102): skill_view finds a plugin's skill only as <plugin>:<skill>,
# and delegate_task has no toolsets argument
if grep -n 'toolsets=' "$R/hermes-tools.md"; then fail "Hermes: delegate_task takes no toolsets"; fi
if grep -nE 'skill_view\("[^:"]*"\)' "$R/hermes-tools.md"; then fail "Hermes: a bare name does not find a plugin's skill"; fi
while IFS= read -r s; do
  [ -f "skills/$s/SKILL.md" ] || fail "Hermes: the guide names a skill that does not exist: $s"
done < <(grep -oE 'skill_view\("beads-superpowers:[a-z-]+"\)' "$R/hermes-tools.md" | sed 's/.*:\(.*\)")/\1/' | grep -v '^skill-name$')

# Kimi: AskUserQuestion needs options, so a question with nothing to pick from goes in plain text
python3 -I - <<'PY' || fail "Kimi: an open question is sent to a tool that needs options"
import json, sys
t = json.load(open(".kimi-plugin/plugin.json"))["skillInstructions"]
sys.exit(0 if "open-ended questions" in t and "ask clarifying questions" not in t else 1)
PY

# Codex: the App keeps showing the parent checkout, and the step numbers point at real steps
grep -qi 'before the first write' "$R/codex-tools.md" || fail "Codex: no warning before work in a worktree that the App does not show"
grep -q 'finishing-a-development-branch`* *Step 2' < <(tr '\n' ' ' < "$R/codex-tools.md") || fail "Codex: the environment check is Step 2 of finishing-a-development-branch"
grep -q '^### Step 2: Detect Environment' skills/finishing-a-development-branch/SKILL.md || fail "finishing-a-development-branch no longer detects the environment in Step 2"
[ "$fails" -eq 0 ] || exit 1
echo "PASS: the agent guides name calls that work"
