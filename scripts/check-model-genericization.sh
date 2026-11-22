#!/usr/bin/env bash
# check-model-genericization.sh — bd-1f5w: hardcoded Claude model names
# (haiku/sonnet/opus/fable) must not appear in harness-neutral distributed
# content — the plugin ships to 12 harnesses where those names mean nothing.
# Skills phrase model choice as capability tiers ("fast/cheap model",
# "stronger model"). Allowlisted as deliberately harness-specific (ADR-0041
# pattern): skills/using-superpowers/references/ and
# example-workflow/agents/yegge.md.
# Eval fixtures under skills/<skill>/evals/ are test data, exempt by path anchor
# on the first root only, when it is a skills tree (sub-project B).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
if [ "$#" -gt 0 ]; then ROOTS=("$@"); else ROOTS=(skills hooks); fi
ALLOW_RE='^[^:]*(skills/using-superpowers/references/|example-workflow/agents/yegge\.md)'   # path-field anchored
FIRST_ROOT="${ROOTS[0]%/}"; EXEMPT_RE=""
[ "$(basename "$FIRST_ROOT")" = skills ] && EXEMPT_RE="^$(printf '%s' "$FIRST_ROOT" | sed 's/[][\.*^$+?(){}|/]/\\&/g')/[^/:]+/evals/"
exempt_evals() { if [ -n "$EXEMPT_RE" ]; then grep -Ev "$EXEMPT_RE"; else cat; fi; }
VIOLATIONS="$(grep -rniE '\b(haiku|sonnet|opus|fable)\b' "${ROOTS[@]}" 2>/dev/null | grep -Ev "$ALLOW_RE" | exempt_evals || true)"
if [ -n "$VIOLATIONS" ]; then
  echo "model-genericization: FAIL — hardcoded model name outside the allowlist (capability tiers only, bd-1f5w):"
  echo "$VIOLATIONS"
  exit 1
fi
echo "model-genericization: OK (no hardcoded Claude model names in harness-neutral content)"
