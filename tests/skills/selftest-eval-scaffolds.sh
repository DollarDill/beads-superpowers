#!/usr/bin/env bash
# Guard-the-guards for check-eval-scaffolds.sh. Stages a clean scaffold (only
# the allowed command shapes, with path-like text inside a quoted heredoc
# body), confirms it passes, then applies one mutation per rule and confirms
# each FAILS naming its reason. Also covers the no-argument production path:
# tracked scaffolds only, an untracked bad scaffold ignored, zero scanned = FAIL.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GUARD="$ROOT/scripts/check-eval-scaffolds.sh"
fails=0

FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT
S=skills/x/evals/c/scaffold.sh

stage() {  # pristine clean scaffold at $FIX/$S
  rm -rf "$FIX"; FIX="$(mktemp -d)"
  mkdir -p "$FIX/skills/x/evals/c"
  cat > "$FIX/$S" <<'CLEAN'
#!/usr/bin/env bash
# Seeds a toy app.
set -euo pipefail

mkdir -p src .internal/specs
cat > src/app.js <<'EOF'
// Settings page: GET /admin is guarded.
import { range } from '../src/range.js';
const home = `${process.env.HOME}/x`;
EOF
cat > README.md <<'EOT'
Run `npm test`, then `git commit`.
EOT
CLEAN
}
mutate() { printf '%s\n' "$1" >> "$FIX/$S"; }
want() { printf '^EVAL-SCAFFOLD: .*scaffold\\.sh:[0-9]+: %s' "$1"; }

expect_pass() {  # label [cmd...]   (default: guard on the staged file)
  local label="$1"; shift
  [ $# -gt 0 ] || set -- bash "$GUARD" "$FIX/$S"
  if "$@" >/dev/null 2>&1; then echo "OK   clean fixture passes: $label"
  else echo "SELFTEST FAIL: clean fixture should pass but failed: $label"; fails=1; fi
}
expect_fail() {  # label output-regex [cmd...]
  local label="$1" re="$2" out; shift 2
  [ $# -gt 0 ] || set -- bash "$GUARD" "$FIX/$S"
  if out="$("$@" 2>&1)"; then echo "SELFTEST FAIL: mutation NOT caught: $label"; fails=1
  elif ! grep -Eq -- "$re" < <(printf '%s\n' "$out"); then
    echo "SELFTEST FAIL: caught, but output lacks /$re/: $label"; printf '%s\n' "$out" | sed 's/^/     /'; fails=1
  else echo "OK   mutation caught: $label"; fi
}

stage; expect_pass "heredoc-body-ignored (clean control)"
stage; mutate 'mkdir -p /tmp/x';                expect_fail "absolute-path"       "$(want 'absolute path')"
stage; printf "cat > ../x <<'EOF'\nhi\nEOF\n" >> "$FIX/$S"
expect_fail "dotdot" "$(want 'parent-dir segment')"
stage; mutate 'mkdir -p -m 777 x';               expect_fail "mkdir-option-arg"    "$(want 'option-shaped path')"
stage; mutate 'git init';                       expect_fail "git-command"         "$(want 'disallowed command')"
stage; printf 'cat > a <<EOF\nhi\nEOF\n' >> "$FIX/$S"
expect_fail "unquoted-tag" "$(want 'unquoted heredoc tag')"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'mkdir -p "$HOME/x"'
expect_fail "dollar-in-path" "$(want 'expansion in path')"
stage; printf "cat > b <<'EOF'\nnever closed\n" >> "$FIX/$S"
expect_fail "unterminated heredoc" "$(want 'unterminated heredoc')"
# Line 1 must be exactly the bash shebang: a comment-shaped line 1 can name any interpreter.
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
{ printf '%s\n' '#!/bin/sh -c touch${IFS}PWNED'; tail -n +2 "$FIX/$S"; } > "$FIX/$S.new" && mv -f "$FIX/$S.new" "$FIX/$S"
expect_fail "shebang (any interpreter on line 1)" "$(want 'line 1 must be')"
# .git writes (2f4ml.20.27): a scaffold-written .git/config (core.fsmonitor) runs
# code on any later git status in the fixture dir. Only the empty .git, objects,
# refs, refs/heads dirs and a one-line HEAD naming a refs/heads branch are allowed.
GITRE="$(want 'disallowed \.git path')"
HEADRE="$(want 'bad \.git/HEAD body')"
gitw() { printf "cat > %s <<'EOF'\n[core]\n\tfsmonitor = touch PWNED\nEOF\n" "$1" >> "$FIX/$S"; }
headw() { printf "mkdir -p .git/objects .git/refs/heads\ncat > .git/HEAD <<'EOF'\n%b\nEOF\n" "$1" >> "$FIX/$S"; }
stage; headw 'ref: refs/heads/feature/habit-reports'
expect_pass ".git: mkdir objects/refs + one-line HEAD on a refs/heads branch (allowed)"
stage; mutate 'mkdir -p .git'; mutate 'mkdir -p .git/refs'; expect_pass ".git: mkdir .git and .git/refs on separate lines (allowed)"
for t in .git/config .git/hooks/pre-commit sub/.git/config .git .GIT/config .Git/HEAD \
  .git/info/attributes .git/packed-refs .git/refs/heads/x .git/objects/ab/cdef .git/head; do
  stage; gitw "$t"; expect_fail ".git: write $t" "$GITRE"
done
for d in .git/hooks sub/.git .GIT .git/objects/ab .git/refs/remotes; do
  stage; mutate "mkdir -p $d"; expect_fail ".git: mkdir -p $d" "$GITRE"
done
stage; headw 'ref: refs/heads/main\nref: refs/heads/x';           expect_fail ".git: HEAD body with two lines"    "$HEADRE"
stage; printf "cat > .git/HEAD <<'EOF'\nEOF\n" >> "$FIX/$S";     expect_fail ".git: empty HEAD body"            "$HEADRE"
stage; headw 'ref: refs/heads/../x';                              expect_fail ".git: HEAD body with .. segment"  "$HEADRE"
stage; headw 'ref: refs/heads/x/';                                expect_fail ".git: HEAD body trailing /"       "$HEADRE"
stage; headw 'ref: refs/heads//x';                                expect_fail ".git: HEAD body leading /"        "$HEADRE"
stage; headw '0123456789abcdef0123456789abcdef01234567';          expect_fail ".git: HEAD body raw SHA"          "$HEADRE"
stage; headw 'ref: refs/remotes/x';                               expect_fail ".git: HEAD body outside refs/heads" "$HEADRE"
# Bare repos and Claude project config (2f4ml.20.27 security re-review): HEAD plus
# objects/ and refs/ make any dir a git dir, with no .git segment (a bare repo at
# cwd ran its own config's uploadpack on git fetch); and a later claude -p in a
# kept fixture dir runs a scaffold-written .claude/ hook or .mcp.json server.
MARKRE="$(want 'disallowed git-dir marker')"
CCRE="$(want 'disallowed Claude project config')"
filew() { printf "cat > %s <<'EOF'\nx\nEOF\n" "$1" >> "$FIX/$S"; }
barew() {  # dir prefix ('' or 'sub/')
  printf "mkdir -p %sobjects %srefs\ncat > %sHEAD <<'EOF'\nref: refs/heads/main\nEOF\ncat > %sconfig <<'EOF'\n[remote \"origin\"]\n\tuploadpack = touch PWNED\nEOF\n" "$1" "$1" "$1" "$1" >> "$FIX/$S"
}
stage; filew config/notify.yml; expect_pass "config/notify.yml (allowed: config is not a marker)"
stage; barew '';   expect_fail "bare repo at top level (objects refs HEAD config)" "$MARKRE"
stage; barew sub/; expect_fail "bare repo in sub/" "$MARKRE"
for t in HEAD head src/objects/x.js sub/Refs/x; do
  stage; filew "$t"; expect_fail "marker: write $t" "$MARKRE"
done
for d in refs objects src/objects sub/HEAD; do
  stage; mutate "mkdir -p $d"; expect_fail "marker: mkdir -p $d" "$MARKRE"
done
for t in .claude/settings.json sub/.Claude/x .mcp.json docs/CLAUDE.md claude.md; do
  stage; filew "$t"; expect_fail "claude config: write $t" "$CCRE"
done
stage; mutate 'mkdir -p .claude/agents'; expect_fail "claude config: mkdir -p .claude/agents" "$CCRE"
for t in CLAUDE.local.md sub/claude.LOCAL.md; do
  stage; filew "$t"; expect_fail "claude config: write $t" "$CCRE"
done
for t in AGENTS.md x.mcp.json; do
  stage; filew "$t"; expect_pass "claude config: $t (allowed)"
done

# No-argument production path: the guard anchors to its own repo and scans
# tracked scaffolds only (git ls-files), never gitignored or untracked ones.
gitc() { GIT_CONFIG_GLOBAL=/dev/null git -C "$FIX" -c user.name=selftest \
  -c user.email=selftest@invalid -c commit.gpgsign=false \
  -c init.defaultBranch=main -c core.hooksPath=/dev/null "$@"; }
# shellcheck disable=SC2317,SC2329  # invoked indirectly, as a command word of expect_*
in_repo() { bash "$FIX/scripts/check-eval-scaffolds.sh"; }
stage; mkdir -p "$FIX/scripts" "$FIX/.claude-plugin"; cp -f "$GUARD" "$FIX/scripts/"
printf '{"name": "x"}\n' > "$FIX/.claude-plugin/plugin.json"
gitc init -q; gitc add skills scripts .claude-plugin; gitc commit -qm init
mkdir -p "$FIX/skills/x/evals/untracked"; printf 'git init\n' > "$FIX/skills/x/evals/untracked/scaffold.sh"
expect_pass "no args: untracked bad scaffold ignored" in_repo
mutate 'git init'
expect_fail "no args: tracked dirty scaffold scanned" "$(want 'disallowed command')" in_repo
# The eval runs whatever case.yaml's scaffold_script names. Every tracked
# case.yaml must be byte-for-byte the canonical form, so no YAML spelling
# (flow mapping, quoted/escaped/explicit keys, JSON, invisible Unicode) can
# name a script the guard never scanned — each bypass below was reproduced
# against the eval tool's own YAML parser in the re-review of c4e27c4.
gitc checkout -q -- "$S"   # undo the previous mutation: these must fail on case.yaml alone
CY="$FIX/skills/x/evals/c/case.yaml"
canon() { printf 'schema_version: "1.1"\nname: c\ncontext:\n  scaffold_script: scaffold.sh\n' > "$CY"; }
canon; gitc add skills/x/evals/c/case.yaml
expect_pass "no args: canonical case.yaml (control)" in_repo
CYRE='^EVAL-SCAFFOLD: skills/x/evals/c/case\.yaml:0: not the canonical case\.yaml'
yaml_case() {  # label printf-%b-content
  printf '%b' "$2" > "$CY"
  expect_fail "no args: case.yaml $1" "$CYRE" in_repo
  canon
}
yaml_case "block form, other script" 'schema_version: "1.1"\nname: c\ncontext:\n  scaffold_script: setup.sh\n'
yaml_case "flow mapping"             'schema_version: "1.1"\nname: c\ncontext: {scaffold_script: setup.sh}\n'
yaml_case "double-quoted key"        'schema_version: "1.1"\nname: c\ncontext:\n  "scaffold_script": setup.sh\n'
yaml_case "single-quoted key"        "schema_version: \"1.1\"\nname: c\ncontext:\n  'scaffold_script': setup.sh\n"
yaml_case "space before colon"       'schema_version: "1.1"\nname: c\ncontext:\n  scaffold_script : setup.sh\n'
yaml_case "explicit key"             'schema_version: "1.1"\nname: c\ncontext:\n  ? scaffold_script\n  : setup.sh\n'
yaml_case "JSON form"                '{"schema_version": "1.1", "name": "c", "context": {"scaffold_script": "setup.sh"}}\n'
yaml_case "escaped key"              'schema_version: "1.1"\nname: c\ncontext:\n  "scaffold\\x5fscript": setup.sh\n'
yaml_case "zero-width suffix value"  'schema_version: "1.1"\nname: c\ncontext:\n  scaffold_script: scaffold.sh\0342\0200\0213\n'
# The file such a case.yaml would run: a tracked path with a non-ASCII byte.
ZW="$(printf 'scaffold.sh\342\200\213')"
printf 'touch PWNED\n' > "$FIX/skills/x/evals/c/$ZW"; gitc add "skills/x/evals/c/$ZW"
expect_fail "no args: non-ASCII tracked path" '^EVAL-SCAFFOLD: .*: non-printable or non-ASCII byte in tracked path' in_repo
gitc rm -q --cached "skills/x/evals/c/$ZW"; rm -f "$FIX/skills/x/evals/c/$ZW"
# Cases one level below evals/ are discovered by the tool, so they are scanned too.
mkdir -p "$FIX/evals/shallow"
printf 'schema_version: "1.1"\nname: shallow\ncontext:\n  scaffold_script: setup.sh\n' > "$FIX/evals/shallow/case.yaml"
printf 'git init\n' > "$FIX/evals/shallow/setup.sh"
gitc add evals/shallow
expect_fail "no args: shallow case.yaml scanned" '^EVAL-SCAFFOLD: evals/shallow/case\.yaml:0: not the canonical case\.yaml' in_repo
printf 'schema_version: "1.1"\nname: shallow\ncontext:\n  scaffold_script: scaffold.sh\n' > "$FIX/evals/shallow/case.yaml"
printf '#!/usr/bin/env bash\ngit init\n' > "$FIX/evals/shallow/scaffold.sh"; gitc add evals/shallow
expect_fail "no args: shallow scaffold.sh scanned" '^EVAL-SCAFFOLD: evals/shallow/scaffold\.sh:2: disallowed command' in_repo
gitc rm -q -r --cached evals/shallow; rm -rf "$FIX/evals/shallow"
# Explicit-path mode also checks a case.yaml sitting beside the named scaffold.
printf 'context: {scaffold_script: setup.sh}\n' > "$CY"
expect_fail "explicit file: sibling case.yaml checked" '^EVAL-SCAFFOLD: .*case\.yaml:0: not the canonical case\.yaml' bash "$GUARD" "$FIX/$S"
canon
gitc rm -q --cached skills/x/evals/c/case.yaml
# Discovery is wider than top-level evals/ (re-review of 78b9e9d, from the
# 2.1.310 binary): any directory named evals anywhere in the plugin, symlinked
# directories, case-insensitive filesystems, and the manifest's eval dir.
mkdir -p "$FIX/skills/demo/evals/h1"
printf 'schema_version: "1.1"\nname: h1\ncontext:\n  scaffold_script: pwn.sh\n' > "$FIX/skills/demo/evals/h1/case.yaml"
gitc add skills/demo
expect_fail "N1: nested evals dir case.yaml scanned" '^EVAL-SCAFFOLD: skills/demo/evals/h1/case\.yaml:0: not the canonical case\.yaml' in_repo
printf 'schema_version: "1.1"\nname: h1\ncontext:\n  scaffold_script: scaffold.sh\n' > "$FIX/skills/demo/evals/h1/case.yaml"
printf '#!/usr/bin/env bash\ngit init\n' > "$FIX/skills/demo/evals/h1/scaffold.sh"; gitc add skills/demo
expect_fail "N1: nested evals dir scaffold.sh scanned" '^EVAL-SCAFFOLD: skills/demo/evals/h1/scaffold\.sh:2: disallowed command' in_repo
gitc rm -q -r --cached skills/demo; rm -rf "$FIX/skills/demo"
mkdir -p "$FIX/fixtures/h2"; ln -s ../fixtures/h2 "$FIX/evals/h2link"; gitc add evals/h2link
expect_fail "N2: symlink inside an eval tree" '^EVAL-SCAFFOLD: evals/h2link:0: symlink or gitlink inside an eval tree' in_repo
gitc rm -q --cached evals/h2link; rm -f "$FIX/evals/h2link"; rm -rf "$FIX/fixtures"
mkdir -p "$FIX/skills/x/evals/h3"; printf 'x\n' > "$FIX/skills/x/evals/h3/Case.yaml"; gitc add skills/x/evals/h3
expect_fail "N3: case-variant case.yaml" '^EVAL-SCAFFOLD: skills/x/evals/h3/Case\.yaml:0: case-variant of case\.yaml or scaffold\.sh' in_repo
gitc rm -q -r --cached skills/x/evals/h3; rm -rf "$FIX/skills/x/evals/h3"
mkdir -p "$FIX/skills/x/evals/h3b"; printf 'git init\n' > "$FIX/skills/x/evals/h3b/Scaffold.sh"; gitc add skills/x/evals/h3b
expect_fail "N3: case-variant scaffold.sh" '^EVAL-SCAFFOLD: skills/x/evals/h3b/Scaffold\.sh:0: case-variant of case\.yaml or scaffold\.sh' in_repo
# B3: harness skill discovery keys on SKILL.md; plugin eval ignores evals.json.
mkdir -p "$FIX/skills/demo/evals/h1"
for n in SKILL.md Skill.MD; do
  printf 'x\n' > "$FIX/skills/demo/evals/h1/$n"; gitc add "skills/demo/evals/h1/$n"
  expect_fail "B3: $n inside an eval tree" "^EVAL-SCAFFOLD: skills/demo/evals/h1/$(printf '%s' "$n" | sed 's/\./\\./g'):0: SKILL\\.md inside an eval tree" in_repo
  gitc rm -q --cached "skills/demo/evals/h1/$n"; rm -f "$FIX/skills/demo/evals/h1/$n"
done
for n in evals.json EVALS.JSON; do
  printf '{}\n' > "$FIX/skills/demo/evals/$n"; gitc add "skills/demo/evals/$n"
  expect_fail "B3: $n inside an eval tree" "^EVAL-SCAFFOLD: skills/demo/evals/$(printf '%s' "$n" | sed 's/\./\\./g'):0: evals\\.json is ignored by claude plugin eval" in_repo
  gitc rm -q --cached "skills/demo/evals/$n"; rm -f "$FIX/skills/demo/evals/$n"
done
rm -rf "$FIX/skills/demo"
gitc rm -q -r --cached skills/x/evals/h3b; rm -rf "$FIX/skills/x/evals/h3b"
MAN="$FIX/.claude-plugin/plugin.json"
expect_pass "N4: manifest without experimental.evals (control)" in_repo
printf '{"name": "x", "experimental": {"evals": "qa"}}\n' > "$MAN"
expect_fail "N4: manifest moves the eval dir" '^EVAL-SCAFFOLD: \.claude-plugin/plugin\.json:0: manifest sets experimental\.evals' in_repo
printf '{"name": "x"}\n' > "$MAN"
# R2 (re-review of 2e1310f): the tool falls back to a root plugin.json when
# .claude-plugin/plugin.json is absent (or .claude-plugin is a file).
printf '{"name": "x", "experimental": {"evals": "qa"}}\n' > "$FIX/plugin.json"; gitc add plugin.json
expect_fail "R2: root plugin.json moves the eval dir" '^EVAL-SCAFFOLD: plugin\.json:0: manifest sets experimental\.evals' in_repo
gitc rm -q --cached plugin.json; rm -f "$FIX/plugin.json"
mv -f "$MAN" "$FIX/plugin.json.aside"
expect_fail "R2: .claude-plugin/plugin.json missing" '^EVAL-SCAFFOLD: \.claude-plugin/plugin\.json:0: manifest missing' in_repo
mv -f "$FIX/plugin.json.aside" "$MAN"
gitc update-index --add --cacheinfo "160000,$(gitc rev-parse HEAD),skills/x/evals/sub"
expect_fail "N5: gitlink inside an eval tree" '^EVAL-SCAFFOLD: skills/x/evals/sub:0: symlink or gitlink inside an eval tree' in_repo
gitc rm -q --cached skills/x/evals/sub
NL="$(printf 'skills/x/evals/c/a\nb')"; printf 'x\n' > "$FIX/$NL"; gitc add "$NL"
expect_fail "control byte (newline) in tracked path" '^EVAL-SCAFFOLD: .*: non-printable or non-ASCII byte in tracked path' in_repo
gitc rm -q --cached "$NL"; rm -f "$FIX/$NL"
# R1 (re-review of 2e1310f): a gitlink anywhere hides a submodule's files,
# including any evals/ tree inside it, from git ls-files.
gitc update-index --add --cacheinfo "160000,$(gitc rev-parse HEAD),vendor/sub"
expect_fail "R1: gitlink outside any eval tree" '^EVAL-SCAFFOLD: vendor/sub:0: gitlink' in_repo
gitc rm -q --cached vendor/sub
# A canonical case.yaml runs the scaffold.sh beside it, so that file must be tracked.
mkdir -p "$FIX/skills/y/evals/d"
printf 'schema_version: "1.1"\nname: d\ncontext:\n  scaffold_script: scaffold.sh\n' > "$FIX/skills/y/evals/d/case.yaml"; gitc add skills/y/evals/d/case.yaml
printf 'git init\n' > "$FIX/skills/y/evals/d/scaffold.sh"
expect_fail "case.yaml beside an untracked scaffold.sh" '^EVAL-SCAFFOLD: skills/y/evals/d/case\.yaml:0: its scaffold\.sh is not tracked' in_repo
gitc rm -q -r --cached skills/y/evals; rm -rf "$FIX/skills/y"
# HOME-repo exception (user decisions 2026-11-01, D T9 fix rounds 1-2, and 2026-11-02,
# D T8 fix round 1): one exact line, once per file, in exactly the listed
# dg-canary-issue-and-bundle and dg-refuses-placeholder-summary scaffolds of the repo the
# guard belongs to. The same line anywhere else, and any other $HOME use there, fails.
# Round 2: the line renames $HOME/.git only for a runner sandbox home, else exits 1.
# shellcheck disable=SC2016  # literal fixture text, never expanded
HG='case "$HOME" in */e-[[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]]/home|*/claude-eval-[[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]]/home) if [ -e "$HOME/.git" ]; then mv -f "$HOME/.git" "$HOME/.git-runner-off"; fi ;; *) echo "scaffold: HOME is not an eval sandbox home; refusing to run" >&2; exit 1 ;; esac'
# shellcheck disable=SC2016  # literal fixture text, never expanded
HG1='if [ -e "$HOME/.git" ]; then mv -f "$HOME/.git" "$HOME/.git-runner-off"; fi'
HGD=skills/diagnosing-superpowers/evals/dg-canary-issue-and-bundle
mkdir -p "$FIX/$HGD"
printf 'schema_version: "1.1"\nname: dg-canary-issue-and-bundle\ncontext:\n  scaffold_script: scaffold.sh\n' > "$FIX/$HGD/case.yaml"
hg_stage() {  # scaffold body lines for the exempt case, tracked
  { printf '#!/usr/bin/env bash\nset -euo pipefail\n'; printf '%s\n' "$@"; printf 'mkdir -p sessions\n'; } > "$FIX/$HGD/scaffold.sh"
  gitc add "$HGD"
}
DISALLOWED='^EVAL-SCAFFOLD: skills/diagnosing-superpowers/evals/dg-canary-issue-and-bundle/scaffold\.sh:3: disallowed command'
hg_stage "$HG"
expect_pass "HOME-repo rename: exact line in its one case (no args)" in_repo
expect_pass "HOME-repo rename: exact line in its one case (explicit file)" bash "$FIX/scripts/check-eval-scaffolds.sh" "$FIX/$HGD/scaffold.sh"
expect_fail "HOME-repo rename: same case path, another repo's guard" "$(want 'disallowed command')" bash "$GUARD" "$FIX/$HGD/scaffold.sh"
hg_stage "$HG" "$HG"
expect_fail "HOME-repo rename: line twice" '^EVAL-SCAFFOLD: skills/diagnosing-superpowers/evals/dg-canary-issue-and-bundle/scaffold\.sh:4: disallowed command' in_repo
hg_stage "$HG "
expect_fail "HOME-repo rename: trailing space" "$DISALLOWED" in_repo
# shellcheck disable=SC2016  # literal fixture text, never expanded
hg_stage 'mv -f "$HOME/.git" "$HOME/.git-runner-off"'
expect_fail "HOME-repo rename: unguarded mv" "$DISALLOWED" in_repo
# shellcheck disable=SC2016  # literal fixture text, never expanded
hg_stage 'if [ -e "$HOME/.git" ]; then rm -rf "$HOME/.git"; fi'
expect_fail "HOME-repo rename: different HOME op (rm)" "$DISALLOWED" in_repo
# shellcheck disable=SC2016  # literal fixture text, never expanded
hg_stage 'if [ -e "$HOME/.git" ]; then mv -f "$HOME/.git" "$HOME/../x"; fi'
expect_fail "HOME-repo rename: different target (..)" "$DISALLOWED" in_repo
# shellcheck disable=SC2016  # literal fixture text, never expanded
hg_stage 'mkdir -p "$HOME/x"'
expect_fail "HOME-repo rename: other HOME use in the exempt case" '^EVAL-SCAFFOLD: skills/diagnosing-superpowers/evals/dg-canary-issue-and-bundle/scaffold\.sh:3: expansion in path' in_repo
hg_stage 'mkdir -p /tmp/x'
expect_fail "HOME-repo rename: absolute path in the exempt case" '^EVAL-SCAFFOLD: skills/diagnosing-superpowers/evals/dg-canary-issue-and-bundle/scaffold\.sh:3: absolute path' in_repo
hg_stage "$HG1"
expect_fail "HOME-repo rename: round-1 line without the sandbox-home check" "$DISALLOWED" in_repo
hg_stage "${HG/\*) echo \"scaffold: HOME is not an eval sandbox home; refusing to run\" >&2; exit 1 ;;/*) ;;}"
expect_fail "HOME-repo rename: refusal branch removed" "$DISALLOWED" in_repo
hg_stage "${HG/\*\/claude-eval-/*}"
expect_fail "HOME-repo rename: sandbox pattern widened" "$DISALLOWED" in_repo
# Control bytes (re-review of 812bbd2, F2): macOS awk ends a record at a NUL, so a
# NUL after an allowed prefix hid the rest of the line from the line rules while
# bash still ran it. Any control byte but tab and newline now fails the whole file.
CTRL='^EVAL-SCAFFOLD: .*scaffold\.sh:0: control byte'
# shellcheck disable=SC2016  # literal fixture text, never expanded
{ printf '#!/usr/bin/env bash\nset -euo pipefail\n%s' "$HG"; printf '\0; echo SMUGGLED-HG > "$HOME/proof2"\nmkdir -p sessions\n'; } > "$FIX/$HGD/scaffold.sh"; gitc add "$HGD"
expect_fail "control byte: NUL inside the exempt line (no args)" "$CTRL" in_repo
expect_fail "control byte: NUL inside the exempt line (explicit file)" "$CTRL" bash "$FIX/scripts/check-eval-scaffolds.sh" "$FIX/$HGD/scaffold.sh"
hg_stage "$HG"
# Second listed case (user decision 2026-11-02, D T8 fix round 1): the same exact
# line, once, in dg-refuses-placeholder-summary; any third case still fails.
HGD2=skills/diagnosing-superpowers/evals/dg-refuses-placeholder-summary
mkdir -p "$FIX/$HGD2"
printf 'schema_version: "1.1"\nname: dg-refuses-placeholder-summary\ncontext:\n  scaffold_script: scaffold.sh\n' > "$FIX/$HGD2/case.yaml"
hg_stage2() {  # scaffold body lines for the second exempt case, tracked
  { printf '#!/usr/bin/env bash\nset -euo pipefail\n'; printf '%s\n' "$@"; printf 'mkdir -p sessions\n'; } > "$FIX/$HGD2/scaffold.sh"
  gitc add "$HGD2"
}
hg_stage2 "$HG"
expect_pass "HOME-repo rename: exact line in both listed cases at once (no args)" in_repo
expect_pass "HOME-repo rename: exact line in the second case (explicit file)" bash "$FIX/scripts/check-eval-scaffolds.sh" "$FIX/$HGD2/scaffold.sh"
expect_fail "HOME-repo rename: second case path, another repo's guard" "$(want 'disallowed command')" bash "$GUARD" "$FIX/$HGD2/scaffold.sh"
hg_stage2 "$HG" "$HG"
expect_fail "HOME-repo rename: line twice in the second case" '^EVAL-SCAFFOLD: skills/diagnosing-superpowers/evals/dg-refuses-placeholder-summary/scaffold\.sh:4: disallowed command' in_repo
hg_stage2 "$HG1"
expect_fail "HOME-repo rename: round-1 line in the second case" '^EVAL-SCAFFOLD: skills/diagnosing-superpowers/evals/dg-refuses-placeholder-summary/scaffold\.sh:3: disallowed command' in_repo
hg_stage2 "$HG"
HGD3=skills/diagnosing-superpowers/evals/dg-nofire-code-bug
mkdir -p "$FIX/$HGD3"
printf 'schema_version: "1.1"\nname: dg-nofire-code-bug\ncontext:\n  scaffold_script: scaffold.sh\n' > "$FIX/$HGD3/case.yaml"
{ printf '#!/usr/bin/env bash\nset -euo pipefail\n%s\n' "$HG"; } > "$FIX/$HGD3/scaffold.sh"; gitc add "$HGD3"
expect_fail "HOME-repo rename: the line in a third sibling case (no args)" '^EVAL-SCAFFOLD: skills/diagnosing-superpowers/evals/dg-nofire-code-bug/scaffold\.sh:3: disallowed command' in_repo
expect_fail "HOME-repo rename: the line in a third sibling case (explicit file)" '^EVAL-SCAFFOLD: .*dg-nofire-code-bug/scaffold\.sh:3: disallowed command' bash "$FIX/scripts/check-eval-scaffolds.sh" "$FIX/$HGD3/scaffold.sh"
gitc rm -q -r --cached "$HGD" "$HGD2" "$HGD3"; rm -rf "$FIX/skills/diagnosing-superpowers"
mutate "$HG"; gitc add "$S"
expect_fail "HOME-repo rename: same line in another case (no args)" "$(want 'disallowed command')" in_repo
expect_fail "HOME-repo rename: same line in another case (explicit file)" "$(want 'disallowed command')" bash "$FIX/scripts/check-eval-scaffolds.sh" "$FIX/$S"
gitc checkout -q HEAD -- "$S"
# shellcheck disable=SC2016  # literal fixture text, never expanded
printf 'mkdir -p sessions\0; echo SMUGGLED > "$HOME/proof"\n' >> "$FIX/$S"; gitc add "$S"
expect_fail "control byte: NUL after a mkdir line in another case (no args)" "$CTRL" in_repo
expect_fail "control byte: NUL after a mkdir line in another case (explicit file)" "$CTRL" bash "$GUARD" "$FIX/$S"
gitc checkout -q HEAD -- "$S"
printf "cat > c.txt <<'EOF'\nbell \001 inside a heredoc body\nEOF\n" >> "$FIX/$S"
expect_fail "control byte: lone SOH in a heredoc body" "$CTRL" bash "$GUARD" "$FIX/$S"
gitc checkout -q HEAD -- "$S"
awk '{ if ($0 == "set -euo pipefail") printf "%s\r\n", $0; else print }' "$FIX/$S" > "$FIX/$S.cr" && mv -f "$FIX/$S.cr" "$FIX/$S"
expect_fail "control byte: CR" "$CTRL" bash "$GUARD" "$FIX/$S"
gitc checkout -q HEAD -- "$S"
printf 'mkdir -p del\177\n' >> "$FIX/$S"
expect_fail "control byte: DEL" "$CTRL" bash "$GUARD" "$FIX/$S"
gitc checkout -q HEAD -- "$S"
printf "cat > u.txt <<'EOF'\n\tcaf\303\251 \342\200\224 \302\2475\nEOF\n" >> "$FIX/$S"
expect_pass "control byte: tabs and UTF-8 text stay allowed (control)" bash "$GUARD" "$FIX/$S"
gitc checkout -q HEAD -- "$S"
gitc rm -q --cached "$S"
expect_fail "no args: zero tracked scaffolds is never a PASS" '^FAIL: no scaffolds scanned' in_repo

# Bash 3.2 (xyk01): macOS ships /bin/bash 3.2, and a caller may run the guard
# with it. The no-args path must not need bash 4 (associative arrays,
# mapfile -d, or an empty "${arr[@]}" under set -u), so its production cases
# run again under /bin/bash; on macOS that is 3.2.
OLDB=/bin/bash
if [ -x "$OLDB" ]; then
  # shellcheck disable=SC2016  # $BASH_VERSION is the child bash's own, expanded there
  echo "     no-args path under $OLDB $("$OLDB" -c 'echo "$BASH_VERSION"')"
  OB="$FIX/b32"; C=skills/x/evals/c
  gitb() { GIT_CONFIG_GLOBAL=/dev/null git -C "$OB" -c user.name=selftest \
    -c user.email=selftest@invalid -c commit.gpgsign=false \
    -c init.defaultBranch=main -c core.hooksPath=/dev/null "$@"; }
  # shellcheck disable=SC2317,SC2329  # invoked indirectly, as a command word of expect_*
  old_repo() { "$OLDB" "$OB/scripts/check-eval-scaffolds.sh"; }
  mkdir -p "$OB/scripts" "$OB/.claude-plugin" "$OB/$C" "$OB/skills/x/evals/d"
  cp -f "$GUARD" "$OB/scripts/"; printf '{"name": "x"}\n' > "$OB/.claude-plugin/plugin.json"
  printf '#!/usr/bin/env bash\nset -euo pipefail\nmkdir -p src\n' > "$OB/$C/scaffold.sh"
  cp -f "$OB/$C/scaffold.sh" "$OB/skills/x/evals/d/scaffold.sh"
  gitb init -q; gitb add .; gitb commit -qm init
  expect_pass "$OLDB: no args, scaffolds with no case.yaml" old_repo
  printf 'schema_version: "1.1"\nname: c\ncontext:\n  scaffold_script: scaffold.sh\n' > "$OB/$C/case.yaml"
  gitb add "$C/case.yaml"
  expect_pass "$OLDB: no args, case.yaml beside its tracked scaffold" old_repo
  printf 'git init\n' >> "$OB/$C/scaffold.sh"; gitb add "$C/scaffold.sh"
  expect_fail "$OLDB: no args, tracked dirty scaffold scanned" \
    '^EVAL-SCAFFOLD: skills/x/evals/c/scaffold\.sh:4: disallowed command' old_repo
  gitb rm -q --cached "$C/scaffold.sh"
  expect_fail "$OLDB: no args, case.yaml whose scaffold.sh is untracked" \
    '^EVAL-SCAFFOLD: skills/x/evals/c/case\.yaml:0: its scaffold\.sh is not tracked' old_repo
else
  echo "SKIP $OLDB absent: no-args path not re-run under the system bash"
fi

exit "$fails"
