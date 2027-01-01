#!/usr/bin/env bash
# tests/skills/test-sdd-scripts.sh — run: bash tests/skills/test-sdd-scripts.sh
set -euo pipefail
SKILL_DIR="$(cd "$(dirname "$0")/../.." && pwd)/skills/subagent-driven-development"
WS="$SKILL_DIR/scripts/sdd-workspace"
TB="$SKILL_DIR/scripts/task-brief"
RP="$SKILL_DIR/scripts/review-package"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cd "$TMP"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t; git init -q . && git commit -q --allow-empty -m init

mkdir -p plans
cat > plans/alpha-plan.md <<'PLAN'
### Task 1: Alpha
alpha body
### Task 2: Second
second body
PLAN
cat > plans/beta-plan.md <<'PLAN'
### Task 1: Beta-One
beta-one body
PLAN

# 1. per-plan directory
dir=$("$WS" plans/alpha-plan.md)
case "$dir" in
  */.internal/sdd/alpha-plan) : ;;
  *) echo "FAIL: unexpected workspace path: $dir"; exit 1 ;;
esac
[ -d "$dir" ] || { echo "FAIL: workspace dir not created"; exit 1; }

# 2. different plans, different directories
dir2=$("$WS" plans/beta-plan.md)
[ "$dir" != "$dir2" ] || { echo "FAIL: two plans shared one workspace"; exit 1; }

# 3. no args -> exit 2
rc=0; "$WS" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: no-arg exit was $rc, want 2"; exit 1; }

# 4. missing plan -> exit 2, no fallback dir
rc=0; "$WS" plans/missing.md >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: missing-plan exit was $rc, want 2"; exit 1; }
[ ! -d "$(git rev-parse --show-toplevel)/.internal/sdd/missing" ] \
  || { echo "FAIL: created a workspace for a missing plan"; exit 1; }

# 5. self-ignoring base
base="$(git rev-parse --show-toplevel)/.internal/sdd"
[ "$(cat "$base/.gitignore")" = "*" ] || { echo "FAIL: base .gitignore not '*'"; exit 1; }

# 6. briefs do not collide across plans
"$TB" plans/alpha-plan.md 1 >/dev/null
"$TB" plans/beta-plan.md 1 >/dev/null
a="$dir/task-1-brief.md"; b="$dir2/task-1-brief.md"
if [ ! -f "$a" ] || [ ! -f "$b" ]; then
  echo "FAIL: briefs not in per-plan dirs"; exit 1
fi
grep -q "alpha body" "$a" || { echo "FAIL: alpha brief has wrong content"; exit 1; }
grep -q "beta-one body" "$b" || { echo "FAIL: beta brief has wrong content"; exit 1; }

# 7. explicit OUTFILE still overrides
"$TB" plans/alpha-plan.md 1 "$TMP/explicit-brief.md" >/dev/null
[ -f "$TMP/explicit-brief.md" ] || { echo "FAIL: OUTFILE override ignored"; exit 1; }

# 8. review-package rejects the old 3-arg shape
echo one > f.txt && git add f.txt && git commit -q -m c1
base_sha=$(git rev-parse HEAD)
echo two >> f.txt && git commit -q -am c2
head_sha=$(git rev-parse HEAD)
rc=0; "$RP" "$base_sha" "$head_sha" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: old-shape review-package exit $rc, want 2"; exit 1; }

# 9. review-package writes into the plan workspace
"$RP" plans/alpha-plan.md "$base_sha" "$head_sha" >/dev/null
found=$(find "$dir" -maxdepth 1 -name 'review-*.diff' | grep -c '' || true)
[ "$found" -eq 1 ] || { echo "FAIL: review diff not in plan workspace (found $found)"; exit 1; }

# --- v6.4.1 additions (behavioural) ---
# 10. same-basename collision -> distinct workspaces, second suffixed with parent dir
mkdir -p docs/alpha docs/beta
printf '### Task 1: A\nbody\n' > docs/alpha/plan.md
printf '### Task 1: B\nbody\n' > docs/beta/plan.md
d1=$("$WS" docs/alpha/plan.md); d2=$("$WS" docs/beta/plan.md)
[ "$d1" != "$d2" ] || { echo "FAIL: same-basename plans share a workspace: $d1"; exit 1; }
case "$d2" in */plan-beta) : ;; *) echo "FAIL: expected <slug>-<parent> suffix, got $d2"; exit 1 ;; esac
[ "$(cat "$d1/plan-path")" = "docs/alpha/plan.md" ] || { echo "FAIL: plan-path marker wrong: $(cat "$d1/plan-path")"; exit 1; }
# 10b. a ../-relative spelling of an owned plan resolves to the same workspace
d1b=$(cd docs/beta && "$WS" ../alpha/plan.md)
[ "$d1b" = "$d1" ] || { echo "FAIL: ../ spelling resolved to a different workspace: $d1b (want $d1)"; exit 1; }
# 10c. third plan with same basename AND same parent dir name -> -N counter
mkdir -p other/beta; printf '### Task 1: C\nbody\n' > other/beta/plan.md
d4=$("$WS" other/beta/plan.md)
case "$d4" in */plan-beta-2) : ;; *) echo "FAIL: expected <slug>-<parent>-2 counter, got $d4"; exit 1 ;; esac
if [ "$d4" = "$d1" ] || [ "$d4" = "$d2" ]; then echo "FAIL: counter workspace collided: $d4"; exit 1; fi
# 11. legacy workspace (no marker) is adopted, not skipped
mkdir -p .internal/sdd/legacy-plan; printf '### Task 1: L\nbody\n' > plans/legacy-plan.md
d3=$("$WS" plans/legacy-plan.md)
[ "$d3" = "$(pwd -P)/.internal/sdd/legacy-plan" ] || { echo "FAIL: legacy workspace not adopted: $d3"; exit 1; }
[ -f "$d3/plan-path" ] || { echo "FAIL: adoption did not write plan-path"; exit 1; }
# 12. review-package range guards -> exit 3
git checkout -q -b rp-test; git commit -q --allow-empty -m one; A=$(git rev-parse HEAD)
git checkout -q -b rp-other "$A~1"; git commit -q --allow-empty -m other; B=$(git rev-parse HEAD)
set +e; "$RP" plans/alpha-plan.md "$A" "$B" >/dev/null 2>&1; rc=$?; set -e
[ "$rc" -eq 3 ] || { echo "FAIL: non-ancestor BASE should exit 3, got $rc"; exit 1; }
set +e; "$RP" plans/alpha-plan.md "$B" "$B" >/dev/null 2>&1; rc=$?; set -e
[ "$rc" -eq 3 ] || { echo "FAIL: empty range should exit 3, got $rc"; exit 1; }
git checkout -q rp-test
# 13. scripts work without exec bits when invoked via bash
cp -rf "$SKILL_DIR/scripts" ./noexec && chmod -x ./noexec/*
out=$(bash ./noexec/task-brief plans/alpha-plan.md 1) || { echo "FAIL: task-brief via bash without exec bit"; exit 1; }
brief_path=${out#wrote }; brief_path=${brief_path%: *}
[ -f "$brief_path" ] || { echo "FAIL: task-brief did not write a brief: $out"; exit 1; }
rc=0; bash ./noexec/review-package plans/alpha-plan.md "$base_sha" "$head_sha" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 0 ] || { echo "FAIL: review-package via bash without exec bit exited $rc"; exit 1; }

# 14. a repo's own committed sdd .gitignore is left alone (create-only)
own=$(mktemp -d); trap 'rm -rf "$TMP" "$own"' EXIT
git init -q "$own"
own_ignore=$'*\n!.gitignore\n!*/\n!*/progress.md'
mkdir -p "$own/.internal/sdd"
printf '%s\n' "$own_ignore" > "$own/.internal/sdd/.gitignore"
printf '### Task 1: One\none\n' > "$own/plan.md"
(cd "$own" && git add -A && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm init)
(cd "$own" && "$WS" plan.md >/dev/null)
[ "$(cat "$own/.internal/sdd/.gitignore")" = "$own_ignore" ] \
  || { echo "FAIL: existing sdd .gitignore was overwritten"; exit 1; }
[ -z "$(cd "$own" && git status --porcelain -- .internal/sdd/.gitignore)" ] \
  || { echo "FAIL: existing sdd .gitignore shows as modified"; exit 1; }

# 15. outside any git repo it fails on every bash: non-zero, nothing created
norepo=$(mktemp -d); trap 'rm -rf "$TMP" "$own" "$norepo"' EXIT
printf '# plan\n' > "$norepo/plan.md"
for b in /bin/bash /opt/homebrew/bin/bash /usr/local/bin/bash; do
  [ -x "$b" ] || continue
  rm -rf "$norepo/.internal"
  rc=0; (cd "$norepo" && GIT_CEILING_DIRECTORIES="$norepo" "$b" "$WS" plan.md >/dev/null 2>&1) || rc=$?
  [ "$rc" -ne 0 ] || { echo "FAIL: sdd-workspace outside a repo exited 0 under $b"; exit 1; }
  [ ! -e "$norepo/.internal" ] || { echo "FAIL: sdd-workspace created .internal outside a repo under $b"; exit 1; }
done

echo "PASS: sdd plan-scoped workspace + callers"
