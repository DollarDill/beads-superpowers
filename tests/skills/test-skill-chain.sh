#!/usr/bin/env bash
# test-skill-chain.sh: each skill hands over to the next one from design to finish,
# the skills page names every skill, and no skill holds a path of the upstream plugin.
set -uo pipefail
ROOT="${CHAIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
cd "$ROOT" || exit 1
fail=0
ok() { if [ "$2" = 0 ]; then echo "PASS: $1"; else echo "FAIL: $1"; fail=1; fi; }

link() { # from | to
  grep -qF "beads-superpowers:$2" "skills/$1/SKILL.md" || grep -qF "**$2**" "skills/$1/SKILL.md"
  ok "$1 hands over to $2" "$?"
}
link brainstorming writing-plans
link writing-plans subagent-driven-development
link writing-plans executing-plans
link executing-plans finishing-a-development-branch
grep -rqF "finishing-a-development-branch" skills/subagent-driven-development
ok "subagent-driven-development hands over to finishing-a-development-branch" "$?"
grep -qF "Beads Completion" skills/verification-before-completion/SKILL.md
ok "verification-before-completion closes the task" "$?"

seen=0
for dir in skills/*/; do
  name=$(basename "$dir"); seen=$((seen + 1))
  grep -qF "$name" docs/reference/skills.md || ok "the skills page names $name" 1
done
if [ "$seen" -gt 0 ]; then ok "the skills page was compared with $seen skills" 0; else ok "the skills page was compared with no skill" 1; fi

stale=$(grep -rnE 'docs/superpowers/|\.superpowers/' skills)
if [ -z "$stale" ]; then ok "no path of the upstream plugin in skills" 0; else ok "no path of the upstream plugin in skills" 1; printf '  %s\n' "$stale"; fi
exit "$fail"
