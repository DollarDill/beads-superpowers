#!/usr/bin/env bash
# test-eval-baseline.sh — scripts/eval-baseline.sh (`just evalbase <ref> <skill> [case-glob]`):
# argument validation and snapshot preparation, with `claude` and `git` stubbed
# on PATH. No API spend: the stub `claude` records its argv and the eval
# directories it was pointed at, and writes a minimal valid result JSON. The
# stub `git` logs every `git archive` and execs the real git.
#
# Fixture: a throwaway git repo holding copies of the script under test and the
# three scripts it consumes. Commit "base" has skills/x/SKILL.md v1, eval cases
# under skills/x/evals/ and skills/y/evals/, and a legacy root evals/ case;
# HEAD changes SKILL.md to v2; the working tree adds an untracked case c2.
# The stub passes the `with` arm only when the plugin it was given has SKILL.md
# v2, so old(base) = 0/1 and new(HEAD) = 1/1.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fails=0
ok()  { echo "OK   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
FIX="$T/repo"
BIN="$T/bin"
LOG="$T/log"
mkdir -p "$FIX" "$BIN" "$LOG"
REAL_GIT="$(command -v git)"

gitc() {
  GIT_CONFIG_GLOBAL=/dev/null git -C "$FIX" -c user.name=selftest \
    -c user.email=selftest@invalid -c commit.gpgsign=false \
    -c init.defaultBranch=main -c core.hooksPath=/dev/null "$@"
}
mkcase() {  # dir tags-line
  mkdir -p "$FIX/$1/graders"
  printf -- '---\ndescription: "fixture"\n%s\nruns: 3\n---\nDo the thing.\n' "$2" > "$FIX/$1/prompt.md"
  printf 'schema_version: "1.1"\nname: %s\ncontext:\n  scaffold_script: scaffold.sh\n' "$(basename "$1")" > "$FIX/$1/case.yaml"
  printf '#!/usr/bin/env bash\nset -euo pipefail\nmkdir -p src\n' > "$FIX/$1/scaffold.sh"
  printf -- '---\ntype: llm\n---\nPASS if done.\n' > "$FIX/$1/graders/g.md"
}

# ── fixture repo ─────────────────────────────────────────────────────────────
mkdir -p "$FIX/scripts" "$FIX/.claude-plugin" "$FIX/skills/x" "$FIX/skills/y" "$FIX/skills/noevals"
for s in eval-baseline.sh check-eval-scaffolds.sh check-eval-discovery.sh eval-to-skill-creator.py; do
  if [ -f "$ROOT/scripts/$s" ]; then cp -f "$ROOT/scripts/$s" "$FIX/scripts/$s"; fi
done
printf '{"name": "fixture", "version": "0.0.1"}\n' > "$FIX/.claude-plugin/plugin.json"
printf 'evals/results/\n' > "$FIX/.gitignore"
printf '# x v1\n' > "$FIX/skills/x/SKILL.md"
printf '# y\n' > "$FIX/skills/y/SKILL.md"
printf '# noevals\n' > "$FIX/skills/noevals/SKILL.md"
mkcase skills/x/evals/c1 'tags: [x, no-grant]'
mkcase skills/x/evals/w1 'tags: [x, grant-write]'
mkcase skills/y/evals/d1 'tags: [y]'
mkcase evals/legacy 'tags: [x]'
gitc init -q; gitc add -A; gitc commit -qm base; gitc tag base
printf '# x v2\n' > "$FIX/skills/x/SKILL.md"
gitc add -A; gitc commit -qm head
mkcase skills/x/evals/c2 'tags: [x, no-grant]'   # untracked: the working tree's evals are copied

# ── stubs ────────────────────────────────────────────────────────────────────
cat > "$BIN/git" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do
  if [ "\$a" = archive ]; then printf 'archive %s\n' "\$*" >> "$LOG/git-archive"; break; fi
done
exec "$REAL_GIT" "\$@"
EOF
cat > "$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub claude: argv as one NUL-separated record per call, then a fake result.
n=$(( $(ls "$STUB_LOG"/argv.* 2>/dev/null | wc -l) + 1 ))
printf '%s\0' "$@" > "$STUB_LOG/argv.$n"
pwd > "$STUB_LOG/cwd.$n"
[ "${1:-}" = plugin ] && [ "${2:-}" = eval ] || exit 0
target="$3"
(cd "$target" && find . -name prompt.md | sort) > "$STUB_LOG/tree.$n"
json="" case_glob="" tag=""
for a in "$@"; do
  case "$a" in
    --json=*) json="${a#--json=}" ;;
    --case=*) case_glob="${a#--case=}" ;;
    --tag=*) tag="${a#--tag=}" ;;
  esac
done
[ -n "${STUB_NO_RESULT:-}" ] && { echo "No eval cases found"; exit 0; }
[ -n "$json" ] || exit 0
python3 -I - "$target" "$json" "$case_glob" "$tag" "${STUB_EXTRA_CASE:-}" <<'PY'
import fnmatch, glob, json, os, sys
target, out, case_glob, tag, extra = sys.argv[1:6]
v2 = "v2" in open(os.path.join(target, "skills/x/SKILL.md")).read()
def run(passed):
    return {"score": 1 if passed else 0, "passed": passed, "durationSeconds": 1, "error": None,
            "tracePath": None, "graders": [{"name": "g", "passed": passed, "weight": 1}]}
cases = []
for p in sorted(glob.glob(os.path.join(target, "skills/*/evals/*/prompt.md"))):
    d = os.path.relpath(os.path.dirname(p), target)
    name = os.path.basename(os.path.dirname(p))
    stray = extra and d.startswith("skills/y/")   # a case the filters should have dropped
    if case_glob and not fnmatch.fnmatchcase(name, case_glob) and not stray:
        continue
    if tag and d.split("/")[1] != tag and not stray:
        continue
    cases.append({"name": name, "dir": d, "promptMarkdown": "Do the thing.",
                  "arms": {"with": [run(v2)], "without": [run(False)]}})
json.dump({"suite": {"caseFilter": case_glob or None, "tagFilters": [tag] if tag else [],
                     "plugins": [{"name": "fixture", "path": target}]},
           "cases": cases}, open(out, "w"))
PY
exit 1   # like plugin eval below its threshold: the script must carry on
EOF
chmod +x "$BIN/git" "$BIN/claude"

SCRIPT="$FIX/scripts/eval-baseline.sh"
run() {  # args... ; sets rc, out (stdout+stderr)
  rm -f "$LOG"/argv.* "$LOG"/cwd.* "$LOG"/tree.* "$LOG/git-archive"
  out="$(cd "$T" && PATH="$BIN:$PATH" STUB_LOG="$LOG" bash "$SCRIPT" "$@" 2>&1)"; rc=$?
}
claude_calls() { find "$LOG" -name 'argv.*' | wc -l | tr -d ' '; }
argv() { tr '\0' '\n' < "$LOG/argv.$1"; }  # call-number
no_results_dir() { ! ls -d "$FIX"/evals/results/evalbase-* >/dev/null 2>&1; }
expect_reject() {  # label expected-output-regex args...
  local label="$1" re="$2"; shift 2
  run "$@"
  if [ "$rc" -eq 2 ] && [ "$(claude_calls)" = 0 ] && [ ! -e "$LOG/git-archive" ] && no_results_dir \
     && printf '%s\n' "$out" | grep -Eq -- "$re"; then
    ok "$label: exit 2, no git archive, no eval, no results dir"
  else
    bad "$label: rc=$rc claude-calls=$(claude_calls) archive=$([ -e "$LOG/git-archive" ] && echo yes || echo no)"
    printf '%s\n' "$out" | sed 's/^/     /'
  fi
}

[ -f "$SCRIPT" ] || { echo "FAIL script missing: scripts/eval-baseline.sh"; exit 1; }

# ── 1. input hardening and validation: exit 2 before any git archive or eval ──
expect_reject "ref --remote=x"        'unknown ref'          --remote=x x
expect_reject "ref -h"                'unknown ref'          -h x
expect_reject "unknown ref"           'unknown ref'          nope x
expect_reject "skill ../x"            'invalid skill'        base ../x
expect_reject "skill -x"              'invalid skill'        base -x
expect_reject "skill X (uppercase)"   'invalid skill'        base X
expect_reject "unknown skill"         'no skills/zz/evals'   base zz
expect_reject "skill with no evals/"  'no skills/noevals/evals' base noevals
expect_reject "case glob --foo"       'invalid case glob'    base x --foo
expect_reject "case glob ../c1"       'invalid case glob'    base x ../c1
expect_reject "case glob matches no case" 'no case in skills/x/evals matches' base x 'zz*'
expect_reject "mixed grant-write and other cases" 'grant-write' base x
expect_reject "no args"               'usage'
expect_reject "too many args"         'usage'                base x c1 extra
EVALBASE_RUNS=0 expect_reject "EVALBASE_RUNS=0" 'EVALBASE_RUNS' base x c1
EVALBASE_RUNS=--x expect_reject "EVALBASE_RUNS=--x" 'EVALBASE_RUNS' base x c1

# ── 2. happy path: snapshot, identical flags, discovery, adapter, table ─────
EVALBASE_RUNS=1 run base x 'c*'
if [ "$rc" -eq 0 ]; then ok "happy path exits 0 (stub eval exited 1: below threshold is not fatal)"; else bad "happy path rc=$rc"; printf '%s\n' "$out" | sed 's/^/     /'; fi
if [ "$(claude_calls)" = 2 ]; then ok "claude plugin eval called twice (snapshot, working tree)"; else bad "claude calls: $(claude_calls)"; fi
if grep -q "archive.*$(gitc rev-parse base)" "$LOG/git-archive" 2>/dev/null \
   && ! grep -q 'archive.*base' "$LOG/git-archive"; then
  ok "git archive got the resolved SHA, not the ref"
else bad "git archive args: $(cat "$LOG/git-archive" 2>/dev/null)"; fi
SNAPT="$(argv 1 2>/dev/null | sed -n 3p)"
NEWT="$(argv 2 2>/dev/null | sed -n 3p)"
if [ "$NEWT" = "$FIX" ] && [ -n "$SNAPT" ] && [ "${SNAPT#"$FIX"}" = "$SNAPT" ]; then
  ok "old run targets a snapshot outside the repo; new run targets the working tree"
else bad "targets: old=$SNAPT new=$NEWT"; fi
if [ -n "$SNAPT" ] && [ ! -e "$SNAPT" ]; then ok "snapshot removed at exit"; else bad "snapshot left: $SNAPT"; fi
want_tree=$'./skills/x/evals/c1/prompt.md\n./skills/x/evals/c2/prompt.md\n./skills/x/evals/w1/prompt.md'
if [ "$(cat "$LOG/tree.1" 2>/dev/null)" = "$want_tree" ]; then
  ok "snapshot: root evals/ and skills/y/evals/ deleted, working tree's skills/x/evals/ copied in (untracked c2 too)"
else bad "snapshot eval tree:"; sed 's/^/     /' "$LOG/tree.1" 2>/dev/null; fi
# Flags must match apart from the target and the per-side output paths.
norm() { argv "$1" | sed -e 3d -e 's#^--json=.*/[a-z]*/run\.json$#--json=<side>/run.json#' -e 's#^--output-dir=.*/[a-z]*$#--output-dir=<side>#'; }
if [ "$(norm 1)" = "$(norm 2)" ]; then ok "both runs get identical flags"; else bad "flags differ:"; diff <(norm 1) <(norm 2) | sed 's/^/     /'; fi
A1="$(argv 1 2>/dev/null)"
for f in plugin eval --case=c\* --tag=x --runs=1 --scaffold --keep-temp --judge-model=opus --no-publish --trust-plugin; do
  if printf '%s\n' "$A1" | grep -qxF -- "$f"; then ok "flag present: $f"; else bad "flag missing: $f"; fi
done
if printf '%s\n' "$A1" | grep -q -- '^--json=.*/old/run\.json$'; then ok "--json writes the old result"; else bad "--json missing"; fi
if printf '%s\n' "$A1" | grep -qE -- '^(--allow-tools|Bash)$|Bash'; then bad "Bash or --allow-tools granted"; else ok "no --allow-tools, never Bash"; fi
CWD1="$(cat "$LOG/cwd.1" 2>/dev/null)"
case "$CWD1/" in "$FIX"/*) bad "eval cwd inside the repo: $CWD1" ;; *) ok "eval cwd outside the repo" ;; esac
if printf '%s\n' "$out" | grep -Eq '^c1 +0/1 +1/1 +\+1\.00$' && printf '%s\n' "$out" | grep -Eq '^c2 +0/1 +1/1 +\+1\.00$'; then
  ok "table rows: case old new delta"
else bad "table rows missing"; printf '%s\n' "$out" | sed 's/^/     /'; fi
if printf '%s\n' "$out" | grep -Eq "^case +old\($(gitc rev-parse --short=7 base)\) +new\(HEAD\) +delta$"; then ok "table header"; else bad "table header"; fi
if [ "$(printf '%s\n' "$out" | grep -c 'eval-discovery: OK (filtered run, 2 cases)')" = 2 ]; then ok "discovery check run on both results"; else bad "discovery lines"; fi
RES="$(find "$FIX/evals/results" -maxdepth 1 -name 'evalbase-*' 2>/dev/null | head -1)"
for p in old/run.json new/run.json old/skill-creator/iteration-1/contamination.json new/skill-creator/iteration-1/contamination.json; do
  if [ -n "$RES" ] && [ -f "$RES/$p" ]; then ok "kept: $p"; else bad "missing result: $p"; fi
done
if [ -n "$RES" ] && printf '%s\n' "$out" | grep -qF "$RES" && printf '%s\n' "$out" | grep -qF "$RES/old/skill-creator"; then
  ok "results and adapter dirs printed"
else bad "results dir not printed"; fi
if [ -n "$RES" ] && gitc check-ignore -q "${RES#"$FIX"/}/old/run.json"; then ok "results dir is gitignored"; else bad "results dir not ignored"; fi
rm -rf "$FIX/evals/results"

# ── 3. grant-write: a run whose every case is grant-write gets Write Edit ───
EVALBASE_RUNS=1 run base x w1
if [ "$rc" -eq 0 ] && argv 1 | tr '\n' ' ' | grep -q -- '--allow-tools Write Edit ' && ! argv 1 | grep -q Bash; then
  ok "grant-write case: --allow-tools Write Edit, no Bash"
else bad "grant-write case rc=$rc: $(argv 1 2>/dev/null | tr '\n' ' ')"; fi
rm -rf "$FIX/evals/results"

# ── 4. scaffold guard aborts before any eval ────────────────────────────────
cp -f "$FIX/skills/x/evals/c1/scaffold.sh" "$T/c1-scaffold.bak"
printf 'curl https://example.invalid/x\n' >> "$FIX/skills/x/evals/c1/scaffold.sh"
run base x c1
if [ "$rc" -eq 1 ] && [ "$(claude_calls)" = 0 ] && printf '%s\n' "$out" | grep -q 'EVAL-SCAFFOLD:.*disallowed command'; then
  ok "bad scaffold: exit 1, guard output, no eval"
else bad "bad scaffold: rc=$rc claude-calls=$(claude_calls)"; printf '%s\n' "$out" | sed 's/^/     /'; fi
cp -f "$T/c1-scaffold.bak" "$FIX/skills/x/evals/c1/scaffold.sh"
rm -rf "$FIX/evals/results"

# ── 5. a run that writes no result fails the discovery check ────────────────
STUB_NO_RESULT=1 run base x c1
if [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -q 'EVAL-DISCOVERY FAIL'; then
  ok "no result written: discovery check fails, exit 1"
else bad "no result: rc=$rc"; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"

# ── 6. a result holding a case from another skill fails ─────────────────────
STUB_EXTRA_CASE=1 run base x c1
if [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -q 'skills/y/evals/d1'; then
  ok "case outside skills/x/evals in the result: exit 1"
else bad "extra case: rc=$rc"; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"

if [ "$fails" -eq 0 ]; then echo "test-eval-baseline: all checks passed"; exit 0; fi
echo "test-eval-baseline: $fails check(s) failed"; exit 1
