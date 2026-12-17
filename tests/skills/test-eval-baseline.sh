#!/usr/bin/env bash
# test-eval-baseline.sh — scripts/eval-baseline.sh (`just evalbase <ref> <skill> [case-glob]`):
# argument validation and snapshot preparation, with `claude` and `git` stubbed
# on PATH. No API spend: the stub `claude` records its argv and the eval
# directories it was pointed at, and writes a minimal valid result JSON. The
# stub `git` logs every `git archive` and every `git rev-parse` argv, and execs
# the real git. Symlink fixtures (refs built with a temp index, never on disk in
# the fixture's working tree) point at victim dirs inside the same mktemp dir.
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
mkcase() {  # dir tags-line [allowed_tools-line or other front-matter lines]
  mkdir -p "$FIX/$1/graders"
  printf -- '---\ndescription: "fixture"\n%s\n%sruns: 3\n---\nDo the thing.\n' "$2" "${3:+$3$'\n'}" > "$FIX/$1/prompt.md"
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
mkcase skills/x/evals/c1 'tags: [x, no-grant]' 'allowed_tools: [Read, Glob, Grep, Skill]'
mkcase skills/x/evals/w1 'tags: [x, grant-write]' 'allowed_tools: [Read, Skill, Write, Edit]'
mkcase skills/y/evals/d1 'tags: [y]'
# Skill z: prefixed write markers. Skill m: tag and allowed_tools disagree, or
# a list not written as a one-line [a, b] flow list.
mkdir -p "$FIX/skills/z" "$FIX/skills/m"
printf '# z\n' > "$FIX/skills/z/SKILL.md"
printf '# m\n' > "$FIX/skills/m/SKILL.md"
mkcase skills/z/evals/zw-agent 'tags: [z, zz-agent-write, core-behaviour]' 'allowed_tools: [Read, Skill, Agent, Write, Edit]'
mkcase skills/z/evals/zn 'tags: [z, zz-core, core-fire]' 'allowed_tools: [Read, Glob, Grep, Skill]'
mkcase skills/z/evals/zw-grant 'tags: [z, zz-grant-write, core-fire]' 'allowed_tools: [Read, Skill, Edit]'
mkcase skills/m/evals/m-tag-only 'tags: [m, mm-grant-write]' 'allowed_tools: [Read, Skill]'
mkcase skills/m/evals/m-tools-only 'tags: [m, mm-core]' 'allowed_tools: [Read, Skill, Write]'
mkcase skills/m/evals/m-no-tools 'tags: [m, grant-write]'
mkcase skills/m/evals/m-block-list 'tags: [m, mm-grant-write]' $'allowed_tools:\n  - Read\n  - Write'
mkcase skills/m/evals/m-body-only 'tags: [m, mm-grant-write]' $'allowed_tools: [Read]\n---\nallowed_tools: [Write, Edit]'
# Skill f: front-matter delimiters as plugin eval reads them (--- plus optional
# spaces/tabs and CR; CRLF lines). Bytes written exactly with printf %b.
mkdir -p "$FIX/skills/f"
printf '# f\n' > "$FIX/skills/f/SKILL.md"
mkraw() {  # dir prompt.md-bytes (%b escapes)
  mkcase "$1" 'tags: [f]'
  printf '%b' "$2" > "$FIX/$1/prompt.md"
}
mkraw skills/f/evals/f-crlf-grant '---\r\ndescription: "fixture"\r\ntags: [f, ff-grant-write]\r\nallowed_tools: [Read, Write]\r\nruns: 3\r\n---\r\nDo the thing.\r\n'
mkraw skills/f/evals/f-crlf-tag-only '---\r\ndescription: "fixture"\r\ntags: [f, ff-grant-write]\r\nallowed_tools: [Read]\r\nruns: 3\r\n---\r\nDo the thing.\r\n'
mkraw skills/f/evals/f-crlf-sp-grant '--- \r\ndescription: "fixture"\r\ntags: [f, ff-grant-write]\r\nallowed_tools: [Read, Edit]\r\nruns: 3\r\n---\t\r\nallowed_tools:\r\n  - Read\r\n'
mkraw skills/f/evals/f-open-sp '--- \ndescription: "fixture"\ntags: [f, ff-grant-write]\nallowed_tools: [Read, Write]\nruns: 3\n---\nDo the thing.\n'
mkraw skills/f/evals/f-close-sp-body-grant '---\ndescription: "fixture"\ntags: [f, ff-core]\nallowed_tools: [Read]\nruns: 3\n--- \t\ntags: [f, ff-grant-write]\nallowed_tools: [Write, Edit]\n'
mkraw skills/f/evals/f-close-sp-body-refuse '---\ndescription: "fixture"\ntags: [f, ff-grant-write]\nallowed_tools: [Read, Write]\nruns: 3\n---  \nallowed_tools:\n  - Read\n'
# The eval loader strips one leading U+FEFF, then matches /^---\s*\n([\s\S]*?)---\s*\n?/
# (JavaScript \s; the first --- anywhere after the opening line closes, even mid-line).
mkraw skills/f/evals/f-bom-tag-only '\0357\0273\0277---\ndescription: "fixture"\ntags: [f, ff-grant-write]\nallowed_tools: [Read]\nruns: 3\n---\nDo the thing.\n'
mkraw skills/f/evals/f-bom-grant '\0357\0273\0277---\ndescription: "fixture"\ntags: [f, ff-grant-write]\nallowed_tools: [Read, Write]\nruns: 3\n---\nDo the thing.\n'
mkraw skills/f/evals/f-crcr-tag-only '---\r\r\ndescription: "fixture"\ntags: [f, ff-grant-write]\nallowed_tools: [Read]\nruns: 3\n---\nDo the thing.\n'
mkraw skills/f/evals/f-nbsp-open '---\0302\0240\ndescription: "fixture"\ntags: [f, ff-grant-write]\nallowed_tools: [Read, Write]\nruns: 3\n---\nDo the thing.\n'
mkraw skills/f/evals/f-midline-close '---\ntags: [f, ff-grant-write]\ndescription: x---y\nallowed_tools: [Read, Write]\nruns: 3\n---\nDo the thing.\n'
mkraw skills/f/evals/f-dash4-close '---\ntags: [f, ff-grant-write]\n----\nallowed_tools: [Read, Write]\nruns: 3\n---\nDo the thing.\n'
mkraw skills/f/evals/f-bad-utf8 '---\ndescription: "\0377"\ntags: [f, ff-grant-write]\nallowed_tools: [Read, Write]\nruns: 3\n---\nDo the thing.\n'
mkcase evals/legacy 'tags: [x]'
# Other dirs plugin eval would discover at <ref> (5v8y3): any depth, any case.
mkcase docs/evals/odd 'tags: [x]'
mkcase skills/x/sub/evals/deep 'tags: [x]'
mkcase hooks/Evals/up 'tags: [x]'
gitc init -q; gitc add -A; gitc commit -qm base; gitc tag base
printf '# x v2\n' > "$FIX/skills/x/SKILL.md"
gitc add -A; gitc commit -qm head
mkcase skills/x/evals/c2 'tags: [x, no-grant]'   # untracked: the working tree's evals are copied

# ── stubs ────────────────────────────────────────────────────────────────────
cat > "$BIN/git" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do
  if [ "\$a" = archive ]; then printf 'archive %s\n' "\$*" >> "$LOG/git-archive"; break; fi
  if [ "\$a" = rev-parse ]; then printf '%s\n' "\$*" >> "$LOG/git-revparse"; break; fi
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
(cd "$target" && find -L . -name prompt.md | sort) > "$STUB_LOG/tree.$n"   # -L: plugin eval follows symlinked dirs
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
python3 -I - "$target" "$json" "$case_glob" "$tag" "${STUB_EXTRA_CASE:-}" "${STUB_DROP_CASE:-}" <<'PY'
import fnmatch, glob, json, os, sys
target, out, case_glob, tag, extra, drop = sys.argv[1:7]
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
    if name == drop:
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
  rm -f "$LOG"/argv.* "$LOG"/cwd.* "$LOG"/tree.* "$LOG/git-archive" "$LOG/git-revparse"
  out="$(cd "$T" && PATH="$BIN:$PATH" STUB_LOG="$LOG" bash "$SCRIPT" "$@" 2>&1)"; rc=$?
}
claude_calls() { find "$LOG" -name 'argv.*' | wc -l | tr -d ' '; }
argv() { tr '\0' '\n' < "$LOG/argv.$1"; }  # call-number
no_results_dir() { ! ls -d "$FIX"/evals/results/evalbase-* >/dev/null 2>&1; }
expect_reject() {  # label expected-output-regex args...
  local label="$1" re="$2"; shift 2
  run "$@"
  if [ "$rc" -eq 2 ] && [ "$(claude_calls)" = 0 ] && [ ! -e "$LOG/git-archive" ] && no_results_dir \
     && grep -Eq -- "$re" <<< "$out"; then
    ok "$label: exit 2, no git archive, no eval, no results dir"
  else
    bad "$label: rc=$rc claude-calls=$(claude_calls) archive=$([ -e "$LOG/git-archive" ] && echo yes || echo no)"
    printf '%s\n' "$out" | sed 's/^/     /'
  fi
}

[ -f "$SCRIPT" ] || { echo "FAIL script missing: scripts/eval-baseline.sh"; exit 1; }

# Never let a case run if the stub is not what `claude` resolves to: a real claude would spend money.
resolved="$(PATH="$BIN:$PATH" command -v claude || true)"
if [ "$resolved" != "$BIN/claude" ] || [ ! -x "$BIN/claude" ]; then
  echo "FAIL claude stub not in effect (resolves to '${resolved:-nothing}', expected $BIN/claude); aborting before any case"
  exit 1
fi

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
expect_reject "no args"               'usage'
expect_reject "too many args"         'usage'                base x c1 extra
EVALBASE_RUNS=0 expect_reject "EVALBASE_RUNS=0" 'EVALBASE_RUNS' base x c1
EVALBASE_RUNS=--x expect_reject "EVALBASE_RUNS=--x" 'EVALBASE_RUNS' base x c1

# M3: the ref reaches rev-parse after --end-of-options, so it is never an option.
run --remote=x x
if grep -qF -- '--end-of-options --remote=x^{commit}' "$LOG/git-revparse" 2>/dev/null; then
  ok "rev-parse: --end-of-options precedes the ref (--remote=x)"
else bad "rev-parse argv: $(cat "$LOG/git-revparse" 2>/dev/null)"; fi

# ── 2. happy path: snapshot, identical flags, discovery, adapter, table ─────
EVALBASE_RUNS=1 run base x 'c*'
if [ "$rc" -eq 0 ]; then ok "happy path exits 0 (stub eval exited 1: below threshold is not fatal)"; else bad "happy path rc=$rc"; printf '%s\n' "$out" | sed 's/^/     /'; fi
if [ "$(claude_calls)" = 2 ]; then ok "claude plugin eval called twice (snapshot, working tree)"; else bad "claude calls: $(claude_calls)"; fi
if grep -q "archive.*$(gitc rev-parse base)" "$LOG/git-archive" 2>/dev/null \
   && ! grep -q 'archive.*base' "$LOG/git-archive"; then
  ok "git archive got the resolved SHA, not the ref"
else bad "git archive args: $(cat "$LOG/git-archive" 2>/dev/null)"; fi
if grep -qF -- '--end-of-options base^{commit}' "$LOG/git-revparse" 2>/dev/null; then
  ok "rev-parse: --end-of-options precedes the ref (base)"
else bad "rev-parse argv: $(cat "$LOG/git-revparse" 2>/dev/null)"; fi
SNAPT="$(argv 1 2>/dev/null | sed -n 3p)"
NEWT="$(argv 2 2>/dev/null | sed -n 3p)"
if [ "$NEWT" = "$FIX" ] && [ -n "$SNAPT" ] && [ "${SNAPT#"$FIX"}" = "$SNAPT" ]; then
  ok "old run targets a snapshot outside the repo; new run targets the working tree"
else bad "targets: old=$SNAPT new=$NEWT"; fi
if [ -n "$SNAPT" ] && [ ! -e "$SNAPT" ]; then ok "snapshot removed at exit"; else bad "snapshot left: $SNAPT"; fi
want_tree=$'./skills/x/evals/c1/prompt.md\n./skills/x/evals/c2/prompt.md\n./skills/x/evals/w1/prompt.md'
if [ "$(cat "$LOG/tree.1" 2>/dev/null)" = "$want_tree" ]; then
  ok "snapshot: every evals dir deleted (root, skills/y/evals/, docs/evals/, nested, hooks/Evals/), working tree's skills/x/evals/ copied in (untracked c2 too)"
else bad "snapshot eval tree:"; sed 's/^/     /' "$LOG/tree.1" 2>/dev/null; fi
# Flags must match apart from the target and the per-side output paths.
norm() { argv "$1" | sed -e 3d -e 's#^--json=.*/[a-z]*/\([0-9]*\)/run\.json$#--json=<side>/\1/run.json#' -e 's#^--output-dir=.*/[a-z]*/\([0-9]*\)$#--output-dir=<side>/\1#'; }
if [ "$(norm 1)" = "$(norm 2)" ]; then ok "both runs get identical flags"; else bad "flags differ:"; diff <(norm 1) <(norm 2) | sed 's/^/     /'; fi
A1="$(argv 1 2>/dev/null)"
for f in plugin eval --case=c\* --tag=x --runs=1 --scaffold --keep-temp --judge-model=opus --no-publish --trust-plugin; do
  if grep -qxF -- "$f" <<< "$A1"; then ok "flag present: $f"; else bad "flag missing: $f"; fi
done
if grep -q -- '^--json=.*/old/1/run\.json$' <<< "$A1"; then ok "--json writes the old result"; else bad "--json missing"; fi
if grep -qE -- '^(--allow-tools|Bash)$|Bash' <<< "$A1"; then bad "Bash or --allow-tools granted"; else ok "no --allow-tools, never Bash"; fi
CWD1="$(cat "$LOG/cwd.1" 2>/dev/null)"
case "$CWD1/" in "$FIX"/*) bad "eval cwd inside the repo: $CWD1" ;; *) ok "eval cwd outside the repo" ;; esac
if grep -Eq '^c1 +0/1 +1/1 +\+1\.00$' <<< "$out" && grep -Eq '^c2 +0/1 +1/1 +\+1\.00$' <<< "$out"; then
  ok "table rows: case old new delta"
else bad "table rows missing"; printf '%s\n' "$out" | sed 's/^/     /'; fi
if grep -Eq "^case +old\($(gitc rev-parse --short=7 base)\) +new\(HEAD\) +delta$" <<< "$out"; then ok "table header"; else bad "table header"; fi
if [ "$(grep -c 'eval-discovery: OK (filtered run, 2 cases)' <<< "$out")" = 2 ]; then ok "discovery check run on both results"; else bad "discovery lines"; fi
RES="$(find "$FIX/evals/results" -maxdepth 1 -name 'evalbase-*' 2>/dev/null | head -1)"
for p in old/1/run.json new/1/run.json old/1/skill-creator/iteration-1/contamination.json new/1/skill-creator/iteration-1/contamination.json; do
  if [ -n "$RES" ] && [ -f "$RES/$p" ]; then ok "kept: $p"; else bad "missing result: $p"; fi
done
if [ -n "$RES" ] && grep -qF "$RES" <<< "$out" && grep -qF "$RES/old/1/skill-creator" <<< "$out"; then
  ok "results and adapter dirs printed"
else bad "results dir not printed"; fi
if [ -n "$RES" ] && gitc check-ignore -q "${RES#"$FIX"/}/old/1/run.json"; then ok "results dir is gitignored"; else bad "results dir not ignored"; fi
rm -rf "$FIX/evals/results"

# ── 3. grant-write: a run whose every case is grant-write gets Write Edit ───
EVALBASE_RUNS=1 run base x w1
if [ "$rc" -eq 0 ] && grep -q -- '--allow-tools Write Edit ' <<< "$(argv 1 | tr '\n' ' ')" && ! grep -q Bash <<< "$(argv 1)"; then
  ok "grant-write case: --allow-tools Write Edit, no Bash"
else bad "grant-write case rc=$rc: $(argv 1 2>/dev/null | tr '\n' ' ')"; fi
rm -rf "$FIX/evals/results"

# ── 3b. M1: a no-glob run of a skill mixing grant-write and other cases works:
# one invocation per case, Write Edit only for the grant-write case, never Bash,
# the same job list on both sides, one merged table.
EVALBASE_RUNS=1 run base x
if [ "$rc" -eq 0 ] && [ "$(claude_calls)" = 6 ]; then ok "mixed no-glob run: exit 0, 3 invocations per side"
else bad "mixed no-glob run: rc=$rc claude-calls=$(claude_calls)"; printf '%s\n' "$out" | sed 's/^/     /'; fi
k=0
for name in c1 c2 w1 c1 c2 w1; do
  k=$((k + 1))
  A="$(argv "$k" 2>/dev/null)"
  if [ "$name" = w1 ]; then want_grant=yes; else want_grant=no; fi
  got_grant=no
  if grep -q -- '--allow-tools Write Edit ' <<< "$(tr '\n' ' ' <<< "$A")"; then got_grant=yes; fi
  if grep -qxF -- "--case=$name" <<< "$A" && [ "$got_grant" = "$want_grant" ] \
     && ! grep -q Bash <<< "$A" && grep -qxF -- '--tag=x' <<< "$A" \
     && [ "$(grep -c 'prompt.md' "$LOG/tree.$k")" -ge 1 ]; then
    ok "invocation $k: --case=$name, grant=$want_grant, no Bash"
  else bad "invocation $k ($name, want grant=$want_grant): $(printf '%s\n' "$A" | tr '\n' ' ')"; fi
done
for k in 1 2 3; do
  if [ "$(norm "$k")" = "$(norm $((k + 3)))" ]; then ok "job $k: identical flags on both sides"
  else bad "job $k flags differ:"; diff <(norm "$k") <(norm $((k + 3))) | sed 's/^/     /'; fi
done
if grep -Eq '^c1 +0/1 +1/1 +\+1\.00$' <<< "$out" && grep -Eq '^c2 +0/1 +1/1 +\+1\.00$' <<< "$out" \
   && grep -Eq '^w1 +0/1 +1/1 +\+1\.00$' <<< "$out"; then
  ok "mixed no-glob run: one merged table (c1 c2 w1)"
else bad "mixed table"; printf '%s\n' "$out" | sed 's/^/     /'; fi
if [ "$(grep -c 'eval-discovery: OK (filtered run, 1 cases)' <<< "$out")" = 6 ]; then ok "discovery check on every result"; else bad "discovery lines (mixed)"; fi
RES="$(find "$FIX/evals/results" -maxdepth 1 -name 'evalbase-*' 2>/dev/null | head -1)"
n_adapt="$(find "${RES:-/nonexistent}" -path '*/skill-creator/iteration-1/contamination.json' 2>/dev/null | wc -l | tr -d ' ')"
if [ "$n_adapt" = 6 ]; then ok "adapter run on every result"; else bad "adapter outputs: $n_adapt"; fi
rm -rf "$FIX/evals/results"

# ── 3c. M1: grant-write iff allowed_tools lists Write or Edit AND a tag carries
# a write marker (grant-write, *-grant-write, *-agent-write); both sides alike.
EVALBASE_RUNS=1 run base z
if [ "$rc" -eq 0 ] && [ "$(claude_calls)" = 6 ]; then ok "prefixed write markers: exit 0, 3 invocations per side"
else bad "prefixed write markers: rc=$rc claude-calls=$(claude_calls)"; printf '%s\n' "$out" | sed 's/^/     /'; fi
k=0
for name in zn zw-agent zw-grant zn zw-agent zw-grant; do
  k=$((k + 1))
  A="$(argv "$k" 2>/dev/null)"
  if [ "$name" = zn ]; then want_grant=no; else want_grant=yes; fi
  got_grant=no
  if grep -q -- '--allow-tools Write Edit ' <<< "$(tr '\n' ' ' <<< "$A")"; then got_grant=yes; fi
  if grep -qxF -- "--case=$name" <<< "$A" && [ "$got_grant" = "$want_grant" ] \
     && ! grep -q Bash <<< "$A"; then
    ok "prefixed marker invocation $k: --case=$name, grant=$want_grant, no Bash"
  else bad "prefixed marker invocation $k ($name, want grant=$want_grant): $(printf '%s\n' "$A" | tr '\n' ' ')"; fi
done
for k in 1 2 3; do
  if [ "$(norm "$k")" = "$(norm $((k + 3)))" ]; then ok "prefixed marker job $k: identical flags on both sides"
  else bad "prefixed marker job $k flags differ:"; diff <(norm "$k") <(norm $((k + 3))) | sed 's/^/     /'; fi
done
rm -rf "$FIX/evals/results"
EVALBASE_RUNS=1 run base z 'zw*'
if [ "$rc" -eq 0 ] && [ "$(claude_calls)" = 2 ] && grep -q -- '--allow-tools Write Edit ' <<< "$(argv 1 | tr '\n' ' ')" \
   && grep -q -- '--allow-tools Write Edit ' <<< "$(argv 2 | tr '\n' ' ')" && ! grep -q Bash <<< "$(argv 1)" && ! grep -q Bash <<< "$(argv 2)"; then
  ok "all-prefixed-grant selection: one invocation per side, Write Edit on both"
else bad "all-prefixed-grant selection: rc=$rc calls=$(claude_calls) $(argv 1 2>/dev/null | tr '\n' ' ')"; fi
rm -rf "$FIX/evals/results"
expect_reject "write tag, allowed_tools lacks Write/Edit" 'disagree.*m-tag-only'   base m m-tag-only
expect_reject "allowed_tools has Write, no write tag"     'disagree.*m-tools-only' base m m-tools-only
expect_reject "write tag, no allowed_tools at all"        'disagree.*m-no-tools'   base m m-no-tools
expect_reject "allowed_tools as a block list"             'm-block-list.*allowed_tools' base m m-block-list
expect_reject "allowed_tools after the closing --- ignored" 'disagree.*m-body-only' base m m-body-only
expect_reject "every mismatched case named" 'disagree.*m-tag-only.*m-tools-only' base m 'm-t*'

# ── 3d. front-matter delimiters: --- plus optional spaces/tabs and CR, CRLF
# lines; the first such line after the opening one closes; the body is never read.
expect_grant() {  # label case want-grant(yes|no)
  local g1=no g2=no
  EVALBASE_RUNS=1 run base f "$2"
  if grep -q -- '--allow-tools Write Edit ' <<< "$(argv 1 2>/dev/null | tr '\n' ' ')"; then g1=yes; fi
  if grep -q -- '--allow-tools Write Edit ' <<< "$(argv 2 2>/dev/null | tr '\n' ' ')"; then g2=yes; fi
  if [ "$rc" -eq 0 ] && [ "$(claude_calls)" = 2 ] && [ "$g1" = "$3" ] && [ "$g2" = "$3" ] \
     && ! grep -q Bash <<< "$(argv 1)" && ! grep -q Bash <<< "$(argv 2)"; then
    ok "$1: exit 0, grant=$3 on both sides, no Bash"
  else bad "$1 (want grant=$3): rc=$rc calls=$(claude_calls) grant=$g1/$g2"; printf '%s\n' "$out" | sed 's/^/     /'; fi
  rm -rf "$FIX/evals/results"
}
expect_grant "CRLF front matter, write tag + Write"                f-crlf-grant          yes
expect_reject "CRLF front matter, write tag, no Write/Edit"        'disagree.*f-crlf-tag-only' base f f-crlf-tag-only
expect_grant "CRLF with '--- ' opening, tab closing, body ignored" f-crlf-sp-grant       yes
expect_grant "opening '--- ' (trailing space)"                     f-open-sp             yes
expect_grant "closing '--- ' (trailing): body grant lines ignored" f-close-sp-body-grant no
expect_grant "closing '---  ' (trailing): body block list ignored" f-close-sp-body-refuse yes
expect_reject "BOM, write tag, no Write/Edit"                      'disagree.*f-bom-tag-only' base f f-bom-tag-only
expect_grant "BOM, write tag + Write"                              f-bom-grant           yes
expect_reject "opening '---\\r\\r', write tag, no Write/Edit"      'disagree.*f-crcr-tag-only' base f f-crcr-tag-only
expect_grant "opening '---' + NBSP"                                f-nbsp-open           yes
expect_reject "mid-line '---' closes: allowed_tools is body"       'disagree.*f-midline-close' base f f-midline-close
expect_reject "'----' line closes: allowed_tools is body"          'disagree.*f-dash4-close' base f f-dash4-close
expect_reject "front matter not valid UTF-8: refused"              'f-bad-utf8'          base f f-bad-utf8

# ── 4. scaffold guard aborts before any eval ────────────────────────────────
cp -f "$FIX/skills/x/evals/c1/scaffold.sh" "$T/c1-scaffold.bak"
printf 'curl https://example.invalid/x\n' >> "$FIX/skills/x/evals/c1/scaffold.sh"
run base x c1
if [ "$rc" -eq 1 ] && [ "$(claude_calls)" = 0 ] && grep -q 'EVAL-SCAFFOLD:.*disallowed command' <<< "$out"; then
  ok "bad scaffold: exit 1, guard output, no eval"
else bad "bad scaffold: rc=$rc claude-calls=$(claude_calls)"; printf '%s\n' "$out" | sed 's/^/     /'; fi
cp -f "$T/c1-scaffold.bak" "$FIX/skills/x/evals/c1/scaffold.sh"
rm -rf "$FIX/evals/results"

# ── 5. a run that writes no result fails the discovery check ────────────────
STUB_NO_RESULT=1 run base x c1
if [ "$rc" -eq 1 ] && grep -q 'EVAL-DISCOVERY FAIL' <<< "$out"; then
  ok "no result written: discovery check fails, exit 1"
else bad "no result: rc=$rc"; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"

# ── 6. a result holding a case from another skill fails ─────────────────────
STUB_EXTRA_CASE=1 run base x c1
if [ "$rc" -eq 1 ] && grep -q 'skills/y/evals/d1' <<< "$out"; then
  ok "case outside skills/x/evals in the result: exit 1"
else bad "extra case: rc=$rc"; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"

# ── 7. M4: a case-set mismatch on both sides reports both ───────────────────
STUB_DROP_CASE=c2 EVALBASE_RUNS=1 run base x 'c*'
if [ "$rc" -eq 1 ] && grep -q 'EVALBASE FAIL: old: ran' <<< "$out" && grep -q 'EVALBASE FAIL: new: ran' <<< "$out"; then
  ok "case-set mismatch on both sides: both reported"
else bad "both-sides mismatch: rc=$rc"; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"

# ── 8. C1: a ref holding a symlink at or under skills/, scripts/ or evals/ is
# refused (exit 2) before any write, deletion or eval; victims stay intact.
# Refs are built in a temp index, so the fixture's working tree never holds them.
mkref() {  # tag path-to-remove-or-empty symlink-path symlink-target
  (
    export GIT_INDEX_FILE="$T/idx"
    rm -f "$GIT_INDEX_FILE"
    gitc read-tree HEAD || exit 1
    if [ -n "$2" ]; then gitc rm -r -q --cached -- "$2" || exit 1; fi
    blob="$(printf '%s' "$4" | gitc hash-object -w --stdin)" || exit 1
    gitc update-index --add --cacheinfo "120000,$blob,$3" || exit 1
    tree="$(gitc write-tree)" || exit 1
    commit="$(gitc commit-tree "$tree" -p HEAD -m "$1")" || exit 1
    gitc tag "$1" "$commit"
  ) || bad "fixture: cannot build ref $1"
}
# Each victim also holds a file named like the guard copy the script places in
# scripts/ and removes, so a write-then-delete through a symlink shows.
for v in v1 v2 v3 v4 v5; do
  mkdir -p "$T/victim-$v/evals" "$T/victim-$v/foo/evals"
  touch "$T/victim-$v/evals/precious" "$T/victim-$v/foo/evals/precious" "$T/victim-$v/.evalbase-check-eval-scaffolds.sh"
done
mkref sl-skill ""     skills/evil "$T/victim-v1"
mkref sl-skills skills skills     "$T/victim-v2"
mkref sl-scripts scripts scripts  "$T/victim-v3"
mkref sl-evals evals  evals       "$T/victim-v4"
expect_symlink_reject() {  # label ref victim [output-regex]
  local before after
  before="$(cd "$T/$3" && find . | sort)"
  run "$2" x c1
  after="$(cd "$T/$3" && find . | sort)"
  if [ "$rc" -eq 2 ] && [ "$(claude_calls)" = 0 ] && no_results_dir && [ "$before" = "$after" ] \
     && grep -Eq -- "${4:-holds a symlink under skills/, scripts/ or evals/}" <<< "$out"; then
    ok "$1: exit 2, no eval, victim intact"
  else
    bad "$1: rc=$rc claude-calls=$(claude_calls) victim before=[$(printf '%s ' "$before" | tr '\n' ' ')] after=[$(printf '%s ' "$after" | tr '\n' ' ')]"
    printf '%s\n' "$out" | sed 's/^/     /'
  fi
}
expect_symlink_reject "ref with symlinked skills/evil" sl-skill   victim-v1
expect_symlink_reject "ref with symlinked skills"      sl-skills  victim-v2
expect_symlink_reject "ref with symlinked scripts"     sl-scripts victim-v3
expect_symlink_reject "ref with symlinked root evals"  sl-evals   victim-v4
# A symlink the filesystem resolves as skills although git spells it otherwise:
# U+212A KELVIN SIGN folds to k on a case-insensitive APFS volume.
KS="s$(printf '\342\204\252')ills"
mkdir -p "$T/fsprobe/skills"
if [ -d "$T/fsprobe/$KS" ]; then
  mkref sl-kelvin skills "$KS" "$T/victim-v5"
  expect_symlink_reject "ref with a case-folded skills symlink (post-extraction check)" sl-kelvin victim-v5 'symlink at or under skills/ on disk'
else
  echo "SKIP case-folded symlink check: this filesystem does not fold U+212A to k"
fi
# A root-level symlink outside the touched paths (this repo's AGENTS.md) is fine.
mkref rootlink "" AGENTS.md CLAUDE.md
EVALBASE_RUNS=1 run rootlink x 'c*'
if [ "$rc" -eq 0 ] && [ "$(claude_calls)" = 2 ]; then ok "ref with a root-level symlink (AGENTS.md): not refused"
else bad "root-level symlink: rc=$rc claude-calls=$(claude_calls)"; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"
# A symlink named evals outside the touched paths (5v8y3): plugin eval follows
# symlinked dirs, so the snapshot drops the link itself; its target is untouched.
mkdir -p "$T/victim-v6/c"; touch "$T/victim-v6/c/prompt.md"
mkref sl-lib-evals "" lib/evals "$T/victim-v6"
EVALBASE_RUNS=1 run sl-lib-evals x 'c*'
if [ "$rc" -eq 0 ] && [ "$(claude_calls)" = 2 ] && [ -f "$T/victim-v6/c/prompt.md" ] \
   && ! grep -q '^\./lib/' "$LOG/tree.1" 2>/dev/null; then
  ok "ref with a symlinked lib/evals: link dropped from the snapshot, target intact"
else bad "symlinked lib/evals: rc=$rc claude-calls=$(claude_calls) target=$([ -f "$T/victim-v6/c/prompt.md" ] && echo intact || echo GONE)"
  sed 's/^/     /' "$LOG/tree.1" 2>/dev/null; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"
# A find that errors part-way through the evals sweep (an unreadable subdir, say)
# may have left an evals dir in the snapshot: evalbase must stop before any run.
mkdir -p "$T/findbin"
REALFIND="$(command -v find)"
cat > "$T/findbin/find" <<EOF
#!/usr/bin/env bash
"$REALFIND" "\$@"; s=\$?
case " \$* " in *" -iname evals "*) exit 1 ;; esac
exit "\$s"
EOF
chmod +x "$T/findbin/find"
rm -f "$LOG"/argv.* "$LOG"/cwd.* "$LOG"/tree.*
out="$(cd "$T" && PATH="$T/findbin:$BIN:$PATH" STUB_LOG="$LOG" bash "$SCRIPT" base x c1 2>&1)"; rc=$?
if [ "$rc" -eq 1 ] && [ "$(claude_calls)" = 0 ] && grep -q 'cannot list the evals entries' <<< "$out"; then
  ok "find failing during the evals sweep: exit 1 before any eval"
else bad "find failing during the evals sweep: rc=$rc claude-calls=$(claude_calls)"; printf '%s\n' "$out" | sed 's/^/     /'; fi
rm -rf "$FIX/evals/results"

# ── 9. I1: the working-tree plugin root must hold no other checkout ─────────
mkdir -p "$FIX/.worktrees/other"
expect_reject "main checkout with a .worktrees/ entry" 'from a worktree that holds no other checkout' base x c1
rm -rf "$FIX/.worktrees"
gitc worktree add -q "$FIX/nested" base 2>/dev/null || bad "fixture: cannot add nested worktree"
expect_reject "nested worktree inside the plugin root" 'from a worktree that holds no other checkout' base x c1
gitc worktree remove --force "$FIX/nested" || rm -rf "$FIX/nested"
gitc worktree prune

# ── 10. classify() spells invisible characters as \uXXXX escapes (5v8y3) ──────
# A literal U+FEFF or U+00A0 cannot be reviewed in a diff; the BOM, NBSP and
# CRLF fixtures above pin that the escaped spelling behaves the same.
if python3 -I - "$SCRIPT" <<'PY'
import sys
s = open(sys.argv[1], "rb").read()
start = s.index(b"classify() {")
body = s[start:s.index(b"\nPY\n", start)]
sys.exit(0 if body.isascii() else 1)
PY
then ok "classify(): Python body is ASCII (invisible characters escaped)"
else bad "classify(): Python body holds non-ASCII bytes; use \\uXXXX escapes"; fi
# The escaped class must match JavaScript's \s on every BMP code point: the
# fixtures above cover only tab, space, CR/LF, the BOM and NBSP.
if command -v node >/dev/null 2>&1; then
  py_ws="$(python3 -I - "$SCRIPT" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
body = s[s.index("classify() {"):]
cls = re.compile(eval(re.search(r'^ws = (r"[^"\n]*")', body, re.M).group(1)))
print(" ".join("%x" % c for c in range(0x10000) if cls.fullmatch(chr(c))))
PY
)"
  js_ws="$(node -e 'const o=[];for(let c=0;c<0x10000;c++)if(/^\s$/.test(String.fromCharCode(c)))o.push(c.toString(16));console.log(o.join(" "))')"
  if [ -n "$py_ws" ] && [ "$py_ws" = "$js_ws" ]; then ok "classify(): whitespace class matches node's /\\s/ on every BMP code point"
  else bad "classify(): whitespace class differs from node's /\\s/ (python: ${py_ws:-none}; node: $js_ws)"; fi
else echo "SKIP classify() whitespace cross-check: node not found"; fi

if [ "$fails" -eq 0 ]; then echo "test-eval-baseline: all checks passed"; exit 0; fi
echo "test-eval-baseline: $fails check(s) failed"; exit 1
