#!/usr/bin/env bash
# check-askuser-genericization.sh — ADR-0041: the literal Claude Code tool name
# "AskUserQuestion" must not appear in skill content outside the per-harness
# reference files (skills/using-superpowers/references/). Skills use generic
# "structured question tool" phrasing; the universal convention lives in the
# using-superpowers "Asking the User" block. If the ADR-0041 micro-test
# fallback ever ships a name-drop in using-superpowers/SKILL.md, extend
# ALLOW_RE in the same commit.
# Eval fixtures under skills/<skill>/evals/ are test data, exempt by path anchor
# on the search root, when it is a skills tree (sub-project B).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
SEARCH_ROOT="${1:-skills}"   # override for self-testing against a fixture
ALLOW_RE='^[^:]*skills/using-superpowers/references/'   # path-field anchored: content substrings cannot exempt a line
FIRST_ROOT="$SEARCH_ROOT"; EXEMPT_RE=""   # strip every trailing / so skills/ greps and anchors as skills (phnsv)
while [ "${#FIRST_ROOT}" -gt 1 ] && [ "${FIRST_ROOT%/}" != "$FIRST_ROOT" ]; do FIRST_ROOT="${FIRST_ROOT%/}"; done
[ "$(basename "$FIRST_ROOT")" = skills ] && EXEMPT_RE="^$(printf '%s' "$FIRST_ROOT" | sed 's/[][\.*^$+?(){}|]/\\&/g')/[^/:]+/evals/"
exempt_evals() { if [ -n "$EXEMPT_RE" ]; then grep -Ev "$EXEMPT_RE"; else cat; fi; }
VIOLATIONS="$(grep -rn "AskUserQuestion" "$FIRST_ROOT/" 2>/dev/null | grep -Ev "$ALLOW_RE" | exempt_evals || true)"
if [ -n "$VIOLATIONS" ]; then
  echo "askuser-genericization: FAIL — literal AskUserQuestion outside the reference-file allowlist (ADR-0041):"
  echo "$VIOLATIONS"
  exit 1
fi
echo "askuser-genericization: OK (no literal AskUserQuestion in skill content outside references/)"
