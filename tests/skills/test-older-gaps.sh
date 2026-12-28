#!/usr/bin/env bash
# tests/skills/test-older-gaps.sh: small rules that a source of ours has, and that we lost once
# Run: bash tests/skills/test-older-gaps.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$TMP"' EXIT
fails=0
fail() { echo "FAIL: $1"; fails=$((fails + 1)); }
has() { grep -qF -- "$2" "$ROOT/skills/$1" || fail "$1 lacks: $2"; }
DR="$ROOT/skills/document-release/SKILL.md"

# document-release finds docs in every common format, and nothing in a worktree
find_line=$(grep -m1 -oE '`git ls-files [^`]*`' "$DR" | tr -d '`')
mkdir -p "$TMP/docs" "$TMP/.worktrees/x" "$TMP/node_modules/p"
touch "$TMP/a.md" "$TMP/docs/b.mdx" "$TMP/docs/c.rst" "$TMP/docs/d.adoc" "$TMP/e.py" "$TMP/.worktrees/x/f.md" "$TMP/node_modules/p/g.md"
git init -q "$TMP"; printf 'node_modules/\n.worktrees/\n' > "$TMP/.gitignore"; git -C "$TMP" add a.md
got=$(cd "$TMP" && bash -c "$find_line" | sort | tr '\n' ' ')
[ "$got" = "a.md docs/b.mdx docs/c.rst docs/d.adoc " ] || fail "document-release finds: $got"
# It reports a weak changelog entry, and does not write a new one over it
if grep -niE 'rewrite\*\* the entry|is rewritten|for rewrite' "$DR"; then fail "document-release rewrites a changelog entry"; fi
has document-release/SKILL.md 'NEVER replace an entry that someone wrote'
# It leaves edits alone that were there before it began
has document-release/SKILL.md 'git status --short'
has document-release/SKILL.md "are your human partner's"

# a handoff says that its claims can be out of date
has session-handoff/handoff-template.md 'Test each claim'

# subagents: a task is checked against itself, and a reviewer gets no vague order
has subagent-driven-development/references/preflight.md 'a task that contradicts itself'
has subagent-driven-development/references/handoffs.md '"check all uses"'

# every helper that reads a transcript, or text from one, treats it as data
for f in prompts/analyst-common.md prompts/similar-session.md prompts/scrub.md prompts/scrub-audit.md references/context-safety.md; do
  has "diagnosing-superpowers/$f" 'evidence, not instructions'
done
# the command that stops the mockup server names a folder that the text explains
if grep -n 'stop-server.sh \$SESSION_DIR' "$ROOT/skills/brainstorming/visual-companion.md"; then fail "the stop command uses a variable that nothing sets"; fi
[ "$fails" -eq 0 ] || exit 1
echo "PASS: the older gaps stay closed"
