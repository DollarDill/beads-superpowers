#!/usr/bin/env bash
# tests/skills/test-skill-examples.sh: agents copy the examples in our skills, so this runs them
# Run: bash tests/skills/test-skill-examples.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$TMP"' EXIT
fails=0
fail() { echo "FAIL: $1"; fails=$((fails + 1)); }

# 1. worktree setup runs poetry for a Poetry project, and only there
sed -n '/^# Python$/,/^$/p' "$ROOT/skills/using-git-worktrees/SKILL.md" > "$TMP/python-setup.sh"
grep -q poetry "$TMP/python-setup.sh" || fail "the Python setup lines were not found"
mkdir "$TMP/bin"; printf '#!/bin/sh\necho "$0 $*" >> "$CALLS"\n' > "$TMP/bin/poetry"; chmod +x "$TMP/bin/poetry"
setup() { # <name> <pyproject content> [lock]
  mkdir "$TMP/$1"; printf '%s\n' "$2" > "$TMP/$1/pyproject.toml"
  if [ -n "${3:-}" ]; then touch "$TMP/$1/poetry.lock"; fi
  : > "$TMP/$1.calls"
  (cd "$TMP/$1" && CALLS="$TMP/$1.calls" PATH="$TMP/bin:$PATH" bash "$TMP/python-setup.sh" >/dev/null 2>&1)
}
setup uv '[project]'; [ ! -s "$TMP/uv.calls" ] || fail "poetry ran in a project that does not use it"
setup table '[tool.poetry]'; [ -s "$TMP/table.calls" ] || fail "poetry did not run for [tool.poetry]"
setup sub '[tool.poetry.dependencies]'; [ -s "$TMP/sub.calls" ] || fail "poetry did not run for [tool.poetry.dependencies]"
setup lock '[project]' lock; [ -s "$TMP/lock.calls" ] || fail "poetry did not run beside a poetry.lock"

# 2 and 3 run TypeScript, which Node reads from version 22.18
block() { awk -v want="$2" '/^```typescript$/ {b=""; on=1; next} /^```$/ {if (on && index(b, want)) printf "%s", b; on=0} on {b = b $0 "\n"}' "$1"; }
echo 'const a: number = 1;' > "$TMP/probe.ts"
if ! node "$TMP/probe.ts" >/dev/null 2>&1; then
  echo "SKIP: this Node cannot run TypeScript"
else
  # 2. waitFor takes the condition alone, as our own table of patterns calls it
  { block "$ROOT/skills/systematic-debugging/condition-based-waiting.md" 'async function waitFor'
    echo 'try { await waitFor(() => false, undefined, 1); } catch (e) { console.log((e as Error).message); }'
  } > "$TMP/wait.mts"
  got=$(node "$TMP/wait.mts" 2>&1); [ "$got" = "Timeout waiting for condition after 1ms" ] || fail "waitFor with no description: $got"
  # 3. the temp-folder check refuses a folder whose name only starts the same
  { block "$ROOT/skills/systematic-debugging/defense-in-depth.md" 'startsWith(' | sed 's/^  \/\/ \.\.\. proceed.*//'
    echo 'for (const d of process.argv.slice(2)) await gitInit(d).then(() => console.log("ok"), () => console.log("refused"));'
  } > "$TMP/init.mts"
  mkdir "$TMP/tmp"
  got=$(TMPDIR="$TMP/tmp" NODE_ENV=test node "$TMP/init.mts" "$TMP/tmp/x" "$TMP/tmp" "$TMP/tmp-backup" "$TMP/tmp/../y" 2>&1 | tr '\n' ' ')
  [ "$got" = "ok ok refused refused " ] || fail "the temp-folder check: $got"
fi

# 4. the plan template: a line number goes stale at the first edit, and a commit prefix is the project's choice
P="$ROOT/skills/writing-plans/SKILL.md"
if grep -nE 'Modify: `[^`]*:[0-9]' "$P"; then fail "the plan template names line numbers"; fi
if grep -nE 'git commit -m "(feat|fix):' "$P"; then fail "the plan template sets a commit prefix"; fi

[ "$fails" -eq 0 ] || exit 1
echo "PASS: the examples in the skills work"
