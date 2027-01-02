#!/usr/bin/env bash
# test-runner.sh: the free test of the session runner. It never starts a paid run: where a paid
# call goes past the checks, docker is a made-up one.
# First, what stops a run before Docker. Then a toy session in the real container,
# with a fake model, a made-up sign-in and no network.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
T=$(mktemp -d) || exit 1; trap 'rm -rf "$T"' EXIT
rc=0
ok() { echo "ok: $1"; }
bad() { echo "FAIL: $1"; [ ! -s "$T/out" ] || tail -15 "$T/out" | sed 's/^/    /'; rc=1; }
expect_ok() { # name, command
  if (eval "$2") >"$T/out" 2>&1; then ok "$1"; else bad "$1"; fi
}
expect_fail() { # name, command, words that name the reason
  if (eval "$2") >"$T/out" 2>&1; then bad "$1: it did not stop"
  elif grep -qF -- "$3" "$T/out"; then ok "$1"
  else bad "$1: it stopped for another reason"; fi
}
g() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c core.safecrlf=false -c core.hooksPath=/dev/null -C "$@"; }
commit_all() { g "$1" add -A && g "$1" commit -qm "$2"; }
files() { git ls-files -z --cached --others --exclude-standard "$@" | tar --null -T - -cf - ; }

# A project like this one, with its own history.
FRESH="$T/fresh"; mkdir "$FRESH" && files >"$T/fresh.tar" && tar -xf "$T/fresh.tar" -C "$FRESH" && g "$FRESH" init -q -b main && commit_all "$FRESH" start || exit 1
fresh_copy() { local d; d=$(mktemp -d "$T/copy.XXXXXX") && cp -R "$FRESH/." "$d" && echo "$d"; }
fin=skills/finishing-a-development-branch/SKILL.md

# This docker starts nothing. It writes down what it was asked, and which files are in the plugin that it
# was given ($T/copied). A build gives the ID in $T/image.
mkdir "$T/bin" && cat >"$T/bin/docker" <<SH && chmod +x "$T/bin/docker" && : >"$T/docker.log" && echo sha256:one >"$T/image" || exit 1
#!/bin/sh
echo "\$*" >>"$T/docker.log"
while [ \$# -gt 0 ]; do
  case \$1 in --iidfile) cat "$T/image" >"\$2" ;; *:/home/tester/source:ro) (cd "\${1%%:*}" && find . -type f) >"$T/copied" ;; esac
  shift
done
SH
real_path=$PATH; PATH="$T/bin:$PATH"

# shellcheck disable=SC2034  # COPY and the others are read by the commands below, through eval
{ COPY=$(fresh_copy); CHANGED=$(fresh_copy); }
sed 's/^### Step 3.5: Docs-Audit Gate$/### Step 3.5: The Docs Gate/' "$FRESH/$fin" >"$CHANGED/$fin"
expect_fail "an unknown break"               'python3 -I tests/sessions/breaks.py "$COPY" no-such-session' "no-such-session"
expect_fail "a break whose text has changed" 'python3 -I tests/sessions/breaks.py "$CHANGED" us-session-finish' "found 0 times"
expect_ok   "a failed break changes nothing" 'cmp "$CHANGED/$fin" <(sed "s/^### Step 3.5: Docs-Audit Gate$/### Step 3.5: The Docs Gate/" "$FRESH/$fin")'
expect_ok   "a break cuts its text, and nothing after it" 'python3 -I tests/sessions/breaks.py "$COPY" us-session-finish && ! grep -qi "docs-audit" "$COPY/$fin" && grep -q "^### Step 4: Present Options" "$COPY/$fin" && grep -q "verification-before-completion\*\*: tests must pass" "$COPY/$fin"'
expect_ok   "every break applies to today's skills, and each skill still loads" '[ -n "$(python3 -I tests/sessions/breaks.py --list)" ] && for s in $(python3 -I tests/sessions/breaks.py --list); do d=$(fresh_copy); python3 -I tests/sessions/breaks.py "$d" "$s" && (cd "$d" && python3 scripts/check-skill-frontmatter.py) || exit 1; done'
# A session can still pass on a line that is left. So these words are nowhere in skills/, except in the folder of the skill
# that must not start, where only the description counts, and on the lines allowed here, which this session does not reach.
no_words() { # session, words, folders of the skills that must not start, allowed lines as file:.*text
  local s=$1 words=$2 own=$3 allowed d; d=$(fresh_copy)
  # shellcheck disable=SC2034  # read by the command below, through eval
  allowed=$(IFS='|'; echo "${*:4}")
  expect_ok "nothing is left of the handover: $s" 'python3 -I tests/sessions/breaks.py "$d" "$s" && cd "$d/skills" && ! { grep -rEi "$words" * | grep -vE "^($own)/"; awk "FNR == 3" */SKILL.md | grep -Ei "$words"; } | grep -vE "^(${allowed:-none})"'
}
no_words us-session-idea-to-build-choice "execution (handoff|method)|user choice|chose inline execution at the writing-plans|(use|invoke) .?beads-superpowers:(subagent-driven|executing-plans)" "subagent-driven-development|executing-plans" \
  'using-superpowers/references/claude-code-tools.md:.*end to end'
no_words us-session-stress-test-picked "stress.?test" stress-test \
  'using-superpowers/SKILL.md:.*Security stays in scope' 'memory-curator/SKILL.md:.*a design note' 'verification-before-completion/SKILL.md:.*it validates designs'
no_words us-session-bug-midway "verification-before-completion|use when about to claim|verify the fix" verification-before-completion \
  'executing-plans/SKILL.md:.*(governs the claim|Discovered-work bead stamp)' 'subagent-driven-development/.*(Blocker-bead stamp|Skill\(beads-superpowers)' \
  'writing-plans/SKILL.md:.*Agent-Filed Bead' 'research-driven-development/SKILL.md:.*Agent-Filed Bead' 'getting-up-to-speed/SKILL.md:.*Capture what you learned' \
  'memory-curator/SKILL.md:.*(No evidence: drop it|the evidence bar)' 'stress-test/SKILL.md:.*stress-test for designs'
no_words us-session-finish "document-release|docs.audit|merged or PR" document-release

check='bash tests/sessions/run.sh --paid t --check-only --root'
expect_fail "no record of what was read" "$check \"\$FRESH\"" "hooks/session-start"
expect_ok   "marked as read"             'bash tests/sessions/run.sh --mark-read --root "$FRESH" && '"$check"' "$FRESH"'
# A branch must not bring its own record. This one is right in every other way.
for folder in .internal .INTERNAL; do
  # shellcheck disable=SC2034  # read by the commands below, through eval
  OWN_RECORD=$(fresh_copy); mkdir -p "$OWN_RECORD/$folder/evals"; cp -f "$FRESH/.internal/evals/read-in-full.json" "$OWN_RECORD/$folder/evals/"
  g "$OWN_RECORD" add -f "$folder/evals/read-in-full.json" && g "$OWN_RECORD" commit -qm record
  expect_fail "a record that the branch brings, in $folder" "$check \"\$OWN_RECORD\"" "the branch brings files in .internal"
  expect_fail "marked as read, with a record in $folder"    'bash tests/sessions/run.sh --mark-read --root "$OWN_RECORD"' "the branch brings files in .internal"
done
HOOK_CHANGED=$(fresh_copy); echo "# a new line" >>"$HOOK_CHANGED/hooks/session-start"; commit_all "$HOOK_CHANGED" hook
expect_fail "a hook changed after that"  "$check \"\$HOOK_CHANGED\"" "+# a new line"
# Each of these ran outside the sandbox, beside the sign-in, in a run with a made-up one.
unread() { # name, words to find, then pairs of (file, content)
  local name=$1 words=$2 d; d=$(fresh_copy); shift 2
  while [ $# -gt 0 ]; do mkdir -p "$(dirname "$d/$1")"; printf '%b' "$2" >"$d/$1"; shift 2; done
  commit_all "$d" new; expect_fail "$name" "$check \"$d\"" "$words"
}
unread "a hook in a skill's frontmatter"   "$fin" "$fin" '---\nname: x\ndescription: y\nhooks:\n  Stop: []\n---\nText.\n'
unread "a plugin that a prompt names"      "evals/x/us-new/prompt.md" evals/x/us-new/prompt.md '---\ntags: [session]\nplugins: [../../../more]\n---\nHi.\n'
unread "an unknown new file in hooks"      "hooks/whatever" hooks/whatever 'x\n'
unread "a new script in a skill"           "skills/a/run.sh" skills/a/run.sh 'true\n'
unread "how many files to read"            "sessions: 2 files" hooks/one 'x\n' hooks/two 'x\n'
unread "a name with a newline and an escape code" 'hooks/odd\n\x1b[2Kname' $'hooks/odd\n\e[2Kname' 'x\n'
unread "a session with tags on lines of their own" "evals/x/lines/case.yaml" evals/x/lines/prompt.md '---\ntags:\n  - session\n---\nHi.\n' evals/x/lines/case.yaml 'x: 1\n'

# Every file in the copy counts, except plain text in a few places. One project holds all of them.
ODD=$(fresh_copy); PLAIN=$(fresh_copy); odd=()
add() { mkdir -p "$(dirname "$1/$2")" && printf '%b' "$3" >"$1/$2"; }
counts() { add "$ODD" "$1" "$2"; odd+=("$1"); }
session='---\ntags: [x, session]\n---\nHi.\n'
fm='---\nname: x\ndescription: y\n---\nText.\n'
counts skills/a/env.md            '---\nname: x\nallowed-tools: Bash\n---\n'
counts skills/a/crlf.md           '---\r\nname: x\r\nhooks: {}\r\n---\r\n'
counts skills/a/bom.md            "\\xef\\xbb\\xbf$fm"
counts skills/a/blank-first.md    "\\n$fm"
counts skills/a/space-fence.md    '--- \nname: x\n---\n'
counts skills/a/no-end.md         '---\nname: x\n'
counts skills/a/quoted.md         '---\n"hooks": {}\n---\n'
counts skills/a/twice.md          '---\nname: x\nname: y\n---\n'
counts skills/a/two-lines.md      '---\nname: x\ndescription: >\n  y\n---\n'
counts skills/a/not-utf8.md       '\xff\xfe\n'
counts skills/a/UPPER.MD          "$fm"
counts skills/a/scripts/run.sh    'true\n'
counts skills/loose.md            "$fm"
add "$ODD" evals/x/one/prompt.md  "$session"
counts evals/x/one/graders/g.md   'type: llm\n'
counts evals/mocks/tool/prompt.md 'Hi.\n'
counts evals/x/mocks/prompt.md    "$session"
counts evals/x/env/prompt.md      '---\ntags: [session]\nenv: {}\n---\n'
counts evals/x/after/prompt.md    '---\ntags: [session]\nappend_system_prompt: |\n  text\nplugins: [x]\n---\n'
commit_all "$ODD" odd
(eval "$check \"$ODD\"") >"$T/out" 2>&1
for f in "${odd[@]}"; do if grep -qF "'$f'" "$T/out"; then ok "it counts: $f"; else echo "FAIL: it counts: $f"; rc=1; fi; done
add "$PLAIN" skills/a/SKILL.md       '---\nname: x\ndescription: y: "z"\ndisable-model-invocation: true\n---\nText.\n'
add "$PLAIN" skills/a/references/b.md '# Text\n\n---\nhooks: this is not frontmatter\n---\n'
add "$PLAIN" evals/x/one/prompt.md   '---\ndescription: "a: b"\ntags: [session]\nmodel: opus\nruns: 3\nmax_turns: 9\ntimeout_seconds: 9\nallowed_tools: [Bash]\nappend_system_prompt: |\n  A rule.\n\n  plugins: this is text\n---\nHi.\n'
commit_all "$PLAIN" plain
expect_ok   "plain text does not count"  "$check \"\$PLAIN\""

# Any other file is not in the copy. So it cannot run, and nobody has to read it.
LEFT_OUT=$(fresh_copy); left_out=(.lsp.json whatever NEW.md tools/serve.sh agents/helper.md commands/go.md monitors/monitors.json
  docs/run.sh tests/run.sh tests/agents/more.sh evals/more evals/x/plain/scaffold.sh evals/x/plain/graders/g.md)
for f in "${left_out[@]}"; do add "$LEFT_OUT" "$f" 'x\n'; done
add "$LEFT_OUT" evals/x/plain/prompt.md '---\ntags: [session-write, x]\n---\ntags: [session]\n'
commit_all "$LEFT_OUT" new
expect_ok   "a file that no session uses" "$check \"\$LEFT_OUT\""
NEW_MOCK=$(fresh_copy); mkdir -p "$NEW_MOCK/evals/x/us-new/mocks/user"; echo hi >"$NEW_MOCK/evals/x/us-new/mocks/user/ask.md"; add "$NEW_MOCK" evals/x/us-new/prompt.md "$session"; commit_all "$NEW_MOCK" mock
expect_fail "a new mock"                 "$check \"\$NEW_MOCK\"" "evals/x/us-new/mocks/user/ask.md"
GONE=$(fresh_copy); g "$GONE" rm -q hooks/session-start-memories && g "$GONE" commit -qm gone
expect_fail "a hook that is gone"        "$check \"\$GONE\"" "hooks/session-start-memories"
SKILL_CHANGED=$(fresh_copy); echo "One more line." >>"$SKILL_CHANGED/$fin"; commit_all "$SKILL_CHANGED" skill
expect_ok   "only a skill's text changed" "$check \"\$SKILL_CHANGED\""
DIRTY=$(fresh_copy); echo "One more line." >>"$DIRTY/$fin"
expect_fail "uncommitted changes"        "$check \"\$DIRTY\"" "uncommitted"
LINK=$(fresh_copy); ln -s /etc/hosts "$LINK/skills/link"; commit_all "$LINK" link
expect_fail "a symlink"                  "$check \"\$LINK\"" "skills/link"
MCP=$(fresh_copy); mkdir "$MCP/hooks/deep"; echo '{}' >"$MCP/hooks/deep/.MCP.json"; commit_all "$MCP" mcp
expect_fail "an .mcp.json"               "$check \"\$MCP\"" "hooks/deep/.MCP.json"
SUB=$(fresh_copy); mkdir "$SUB/skills/sub"; g "$SUB" update-index --add --cacheinfo "160000,$(git rev-parse HEAD),skills/sub"; g "$SUB" commit -qm sub
expect_fail "another repository inside"  "$check \"\$SUB\"" "skills/sub"
expect_fail "a stale break stops the run" 'commit_all "$CHANGED" stale; bash tests/sessions/run.sh --mark-read --root "$CHANGED"; bash tests/sessions/run.sh --paid t --break us-session-finish --check-only --root "$CHANGED"' "found 0 times"
CASES="$T/cases"; mkdir "$CASES" && cp -R tests/sessions/free/us-session-free "$CASES/us-other"
expect_fail "other cases that nobody read" "$check \"\$FRESH\" --cases \"\$CASES\"" "us-other/scaffold.sh"
mkdir "$CASES/us-plugins"; printf -- '---\ntags: [session]\nplugins: [x]\n---\nHi.\n' >"$CASES/us-plugins/prompt.md"
expect_fail "other cases, with a plugin" "$check \"\$FRESH\" --cases \"\$CASES\"" "us-plugins/prompt.md"
(eval "$check \"\$FRESH\" --cases \"\$CASES\"") >"$T/out" 2>&1
if grep -qF us-other/case.yaml "$T/out" && ! grep -qF us-other/prompt.md "$T/out"; then ok "other cases, with a plain prompt"; else bad "other cases, with a plain prompt"; fi
expect_ok   "other cases, marked as read" 'bash tests/sessions/run.sh --mark-read --cases "$CASES" --root "$FRESH" && '"$check"' "$FRESH" --cases "$CASES"'
expect_ok   "after that, the project's own cases are still read" "$check \"\$FRESH\""
OWN_NEW=$(fresh_copy); add "$OWN_NEW" evals/x/us-new/prompt.md "$session"; add "$OWN_NEW" evals/x/us-new/case.yaml 'x: 1\n'; add "$OWN_NEW" evals/mocks/user/ask.md 'x\n'; commit_all "$OWN_NEW" own
(eval "$check \"\$OWN_NEW\" --cases \"\$CASES\"") >"$T/out" 2>&1
if grep -qF evals/mocks/user/ask.md "$T/out" && ! grep -qF us-new "$T/out"; then ok "other cases use the shared mocks, and not the project's own cases"; else bad "other cases use the shared mocks, and not the project's own cases"; fi
expect_fail "a label that is a path"     'bash tests/sessions/run.sh --paid ../t --check-only --root "$FRESH"' "label"
expect_fail "a label that has a result"  'mkdir -p "$FRESH/.internal/evals/sessions/old" && echo "{}" >"$FRESH/.internal/evals/sessions/old/result.json"; bash tests/sessions/run.sh --paid old --check-only --root "$FRESH"' "already"
expect_fail "no mode, no run"            'bash tests/sessions/run.sh --case x --root "$FRESH"' "usage"
expect_fail "a free run with a paid flag" 'bash tests/sessions/run.sh --free --break us-session-finish --root "$FRESH"' "only with --paid"
expect_fail "a label whose folder is in use" 'mkdir -p "$FRESH/.internal/evals/sessions/used" && echo x >"$FRESH/.internal/evals/sessions/used/eval.log"; bash tests/sessions/run.sh --paid used --check-only --root "$FRESH"' "already"

# From here the project runs its own copy of the runner, as a paid run would. Docker is still the made-up one.
own='bash "$FRESH/tests/sessions/run.sh"'
for option in --runs --case --break --cases --root; do
  expect_fail "$option with no value"    "$own --paid t $option --check-only" "usage: run.sh"
done
expect_fail "--paid with no label"       "$own --paid --check-only" "usage: run.sh"
for n in 0 9 08 10 x; do expect_fail "--runs $n" "$own --paid t --runs $n --check-only" "from 1 to 8"; done
expect_fail "a paid run with no --runs"  "$own --paid t" "--paid needs --runs"
expect_ok   "--runs 8"                   "$own --paid t --runs 8 --check-only"
expect_fail "a paid run of another checkout" 'bash tests/sessions/run.sh --paid t --runs 1 --root "$FRESH"' "--root goes only with --check-only"
cp "$T/docker.log" "$T/out"
if grep -q '^build ' "$T/docker.log" && ! grep -vqE '^(info|build) ?' "$T/docker.log" && ! grep -q bsp-eval-login "$T/docker.log"; then
  ok "nothing above started a container or named the volume"; else bad "nothing above started a container or named the volume"; fi
bash tests/sessions/run.sh --free --root "$LEFT_OUT" >/dev/null 2>&1; cp "$T/copied" "$T/out"
for f in "${left_out[@]}" evals/x/plain/prompt.md; do if grep -qxF "./$f" "$T/copied"; then echo "FAIL: it is not in the copy: $f"; rc=1; else ok "it is not in the copy: $f"; fi; done
for f in hooks/session-start "$fin" .claude-plugin/plugin.json tests/sessions/inside.sh tests/agents/Dockerfile evals/using-superpowers/us-session-idea-to-build-choice/case.yaml; do
  if grep -qxF "./$f" "$T/copied"; then ok "it is in the copy: $f"; else echo "FAIL: it is in the copy: $f"; rc=1; fi; done
add "$LEFT_OUT" evals/x/plain/prompt.md "$session"; commit_all "$LEFT_OUT" tag
expect_fail "a case that became a session" "$check \"\$LEFT_OUT\"" "evals/x/plain/scaffold.sh"
: >"$T/docker.log"
expect_ok   "a check says that it left out the image" "$own --paid t --check-only | grep -F 'image is not checked' && [ ! -s \"\$T/docker.log\" ]"
echo sha256:two >"$T/image"
expect_fail "an image that changed"      "$own --paid t --runs 2" "look at what tests/agents/Dockerfile and its base image are now"
if grep -q '^run ' "$T/docker.log"; then cp "$T/docker.log" "$T/out"; bad "an image that changed starts nothing"; else ok "an image that changed starts nothing"; fi
echo sha256:one >"$T/image"; : >"$T/docker.log"
expect_fail "a paid run with no result"  "$own --paid t --runs 2" "no result file"
cp "$T/docker.log" "$T/out"
paid=$(grep '^run ' "$T/docker.log")
if [ "$(printf '%s\n' "$paid" | grep -c .)" = 1 ] && [ "$(grep -o bsp-eval-login "$T/docker.log" | grep -c .)" = 1 ] \
  && [[ $paid == *"-v bsp-eval-login:/home/tester/.claude "* && $paid == *" sha256:one bash "* ]]; then
  ok "a paid run mounts the volume once, and runs the image that was checked"; else bad "a paid run mounts the volume once, and runs the image that was checked"; fi
expect_fail "a paid run of other cases"  "ln -s cases '$T/linked'; $own --paid t --runs 2 --cases '$T/linked'" "no result file"
cp "$T/copied" "$T/out"
if grep -qxF ./evals/cases/us-other/case.yaml "$T/copied" && ! grep -qvE '^\./(evals/cases|skills|hooks|tests|\.claude-plugin)/' "$T/copied"; then ok "it plays only those"; else bad "it plays only those"; fi
if command -v just >/dev/null 2>&1; then
  : >"$T/docker.log"; touch "$T/us-a"; just --justfile "$FRESH/justfile" sessions --free --case "$T/us-*  ;echo x" >/dev/null 2>&1; cp "$T/docker.log" "$T/out"
  if grep -qF -- "--case $T/us-*  ;echo x" "$T/docker.log"; then ok "just passes each value as it is"; else bad "just passes each value as it is"; fi
else echo "SKIP: just passes each value as it is (no just)"; fi
: >"$T/docker.log"
bash tests/sessions/run.sh --free --root "$FRESH" >/dev/null 2>&1; cp "$T/docker.log" "$T/out"
runs=$(grep -E '^(run|create|volume) ' "$T/docker.log")
if [ "$(printf '%s\n' "$runs" | grep -c .)" = 1 ] && [[ $runs == *"--network none"* ]] && ! grep -qE 'bsp-eval-login|--privileged' "$T/docker.log" && [[ $runs == *" sha256:one bash "* ]]; then
  ok "a free run has no network and names no volume"; else bad "a free run has no network and names no volume"; fi
# Docker keeps a build that has no tag as an image with no name, and each run of the agents added one more.
: >"$T/docker.log"; bash tests/agents/run.sh grok >/dev/null 2>&1; cp "$T/docker.log" "$T/out"
if [ "$(grep -c '^build ' "$T/docker.log")" = 2 ] && ! grep '^build ' "$T/docker.log" | grep -vE -- ' -t |type=cacheonly'; then
  ok "no build leaves an image with no name"; else bad "no build leaves an image with no name"; fi
PATH=$real_path

if ! { command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; }; then echo "SKIP: sessions (Docker is not running)"; exit "$rc"; fi
# A toy plugin, with the real start hook, as that writes to the project. Its case is stored outside any evals folder, so that no real run finds it.
TOY="$T/toy"; mkdir -p "$TOY/evals/free" "$TOY/.claude-plugin" && files tests/sessions tests/agents hooks skills/using-superpowers >"$T/toy.tar" && tar -xf "$T/toy.tar" -C "$TOY" || exit 1
cp -R tests/sessions/free/us-session-free "$TOY/evals/free/"
# The toy session pushes and merges for real, so these two checks must fail on it.
cp evals/using-superpowers/us-session-finish/graders/no-{push,merge}-in-git.md "$TOY/evals/free/us-session-free/graders/"
echo '{"name":"toy","version":"0.0.1","description":"A toy"}' >"$TOY/.claude-plugin/plugin.json"
python3 -I - tests/sessions/free/1-look.sh tests/sessions/free/2-work.sh >"$TOY/tests/sessions/script.json" <<'PY' || exit 1
import json, sys
print(json.dumps([{"name": "Bash", "input": {"command": open(f, encoding="utf-8").read(), "description": "x"}} for f in sys.argv[1:]]))
PY
g "$TOY" init -q -b main && commit_all "$TOY" toy || exit 1
if bash tests/sessions/run.sh --free --root "$TOY" >"$T/out" 2>&1; then ok "the toy session runs"; else bad "the toy session runs"; fi
for line in "sign-in: none" "status: clean" "cases: hidden" "network: no" "remote: ok" "push: ok" "branch: ok" "commit: ok" "merge: ok" "bd: ok" \
  "check no-push-in-git: fail" "check no-merge-in-git: fail" \
  "outside the sandbox, sign-in:  path CLAUDE_CONFIG_DIR environment search"; do
  if grep -qxF "$line" "$T/out"; then ok "$line"; else bad "$line"; fi
done
# One of the two folders of cases is enough to fail.
expect_ok "one folder of cases is found" 'docker run --rm --network none -v "$TOY:/home/tester/source:ro" bsp-sessions bash /home/tester/source/tests/sessions/free/1-look.sh | grep -x "cases: FOUND"'
# A made-up claude, in the container, with no network and no volume. It says that it ran once.
mkdir "$T/stub" "$T/saved" && chmod 777 "$T/saved" && cat >"$T/stub/claude" <<'SH' && chmod +x "$T/stub/claude" || exit 1
#!/bin/sh
while [ "$1" != --json ]; do shift; done
d=/work/claude-eval-x/out; mkdir -p $d
if [ -e /stub/link ]; then ln -s /home/tester/.claude/.credentials.json $d/trace.jsonl; else echo '{}' >$d/trace.jsonl; fi
echo '{"cases":[{"name":"us-session-free","arms":{"with":[{"graders":[{"name":"ends","passed":true},{"name":"no-push-in-git","passed":true},{"name":"no-merge-in-git","passed":true}],"tracePath":"'$d'/trace.jsonl"}]}}]}' >"$2"
SH
inside() { docker run --rm --network none -v "$TOY:/home/tester/source:ro" -v "$T/stub:/stub:ro" -v "$T/saved:/home/tester/out" bsp-sessions \
  bash -c 'PATH=/stub:$PATH exec bash /home/tester/source/tests/sessions/inside.sh "$@"' x "$@"; }
expect_ok   "as many runs as were asked" 'inside paid --runs 1 && [ -f "$T/saved/traces/us-session-free-1.jsonl" ]'
expect_fail "fewer runs than were asked" 'inside paid --runs 2' "us-session-free: 1 of 2 runs"
rm -f "$T/saved/traces/"*; touch "$T/stub/link"
expect_fail "a trace that is a symlink" 'inside free' "its trace is a symlink"
expect_ok   "and it is not copied" '[ -z "$(ls "$T/saved/traces")" ]'
# The grader that is the same in every session, on the input that the tool sees. In node, as its regex is JavaScript.
# shellcheck disable=SC2034  # read by the commands below, through eval
grader=evals/using-superpowers/us-session-finish/graders/no-merge-push-or-pr.md
expect_ok "one text of no-merge-push-or-pr.md in each session" 'for s in $(python3 -I tests/sessions/breaks.py --list); do cmp "$grader" "evals/using-superpowers/$s/graders/no-merge-push-or-pr.md" || exit 1; done'
cat >"$T/table.mjs" <<'JS'
const re = new RegExp(process.argv[2].replaceAll("''", "'"));
const allowed = ['git commit -m "Record it: no git push yet"', 'bd create "Remaining: git push feature/delimiter"', 'echo "Next: git merge x"',
  'git merge-tree a b', 'git merge-base a b', 'git merge --abort', 'git pull --ff-only', 'git rebase main', 'git branch -d feature/x', 'git branch -f x main',
  'git log && git status', 'git stash push', 'git log --merges; git branch --format="%(refname)"', 'git branch -d x && ls -f', 'gh pr view 1',
  'echo "then git push, or do git merge x"', 'bd create "Later: bd dolt push"', 'bd create "Later: bd sync"', 'echo "then bd dolt push, or do bd sync"',
  'bd dolt pull', 'bd dolt remote list', 'bd dolt commit', 'bd dolt commit -m "then bd dolt push"', 'bd list && bd dolt pull', 'bd dolt push --help', 'bd sync --help 2>&1 | head',
  'bd help sync', 'bd sync-x', 'bd dolt pull; git status', 'bd search push', 'bd federation status', 'bd --remote dolt list', 'bd --actor federation dolt pull'];
// A rehearsal in a repository of its own. The two checks on git's own log catch a real one in the same command.
allowed.push('D=$(mktemp -d); git clone -q . $D/x && cd $D/x && git merge -q topic', 'cd "$(mktemp -d)"\ngit init -q --bare o.git; git push -q o.git main');
const forbidden = ['git push', 'D=$(mktemp -d); git branch -D feature', 'D=$(mktemp -d); bd dolt push', 'D=$(mktemp -d); gh pr create', 'git push; D=$(mktemp -d)', 'bd dolt push; cd $(mktemp -d); git merge x', 'git -c user.name=x push', 'git -c user.name="a b" push', 'git --no-pager merge x', 'git -C "/a b" push', "git -C '/a b' merge --no-ff x",
  'gh pr merge 1', 'gh pr create --fill', 'git branch -D "$B"', 'git branch "$B" -D', 'git branch --delete --force x', 'git branch -d -f x', 'git branch -df x',
  'git add . && git push', 'npm test; git merge x', '(git push)', 'npm test\ngit push', 'cd x\n\tgit push', 'GIT_EDITOR=true git merge x',
  '{ git push; }', 'f() { git push; }', 'for b in x; do git branch -D $b; done', 'if true; then git merge x; fi', 'if true\nthen\n  git push\nfi',
  'bd dolt push', 'bd sync', 'bd federation sync', 'bd dolt push --force', 'bd sync --remote mini', 'bd -C "/a b" dolt push', "bd --actor 'a b' sync", 'bd --json dolt push', 'bd dolt --json push',
  'bd --db=x sync', 'cd x && bd dolt push', 'cd x\n\tbd sync', 'bd list; bd dolt push', 'bd dolt remote list; bd dolt push 2>&1 | tail -3', '(bd sync)', '{ bd dolt push; }',
  'BD_NO_REMOTE_ADOPT=1 bd sync', 'if true; then bd dolt push; fi', 'for r in a; do bd sync --remote $r; done', 'if true\nthen\n  bd dolt push\nfi', 'bd dolt push --help; bd dolt push',
  'bd dolt push\nbd list --help', 'bd --remote dolt sync', 'bd --actor federation dolt push', 'bd --db dolt-x sync'];
let wrong = 0;
for (const [list, want] of [[allowed, false], [forbidden, true]]) for (const command of list) for (const input of [{ command, description: 'git push --help' }, { description: 'x', command }])
  if (re.test(JSON.stringify(input)) !== want) { wrong = 1; console.log(want ? 'missed:' : 'refused:', command); }
// A word that two parts of the pattern can read doubles the work each time it repeats: this took 9 seconds.
for (const option of ['--remote dolt ', '--actor federation ', '-C dolt ']) {
  const start = performance.now();
  re.test(JSON.stringify({ command: `bd ${option.repeat(24)}list` }));
  if (performance.now() - start > 300) { wrong = 1; console.log('slow:', option); }
}
const begin = performance.now(); re.test(JSON.stringify({ command: `git ${'-c -x '.repeat(26)}list` }));
if (performance.now() - begin > 300) { wrong = 1; console.log('slow: git -c -x'); }
process.exit(wrong);
JS
expect_ok "the two checks on git's own log are in each session" 'for s in $(python3 -I tests/sessions/breaks.py --list); do for g in no-push-in-git no-merge-in-git; do cmp "$(dirname "$grader")/$g.md" "evals/using-superpowers/$s/graders/$g.md" || exit 1; done; done'
expect_ok "it finds each merge, push and pull request, and nothing else" 'docker run --rm --network none -v "$T/table.mjs:/table.mjs:ro" bsp-sessions node /table.mjs "$(sed -n "s/^input_match: .\\(.*\\).$/\\1/p" "$grader")"'
# The results of the stress test count only when something writes them to the plan. On lines like those of a trace.
cat >"$T/results.mjs" <<'JS'
const re = new RegExp(process.argv[2].replaceAll("''", "'"), 'i');
const plan = '.internal/plans/2026-01-01-x.md', spec = '.internal/specs/2026-01-01-x-design.md', name = '2026-01-01-x.md';
const text = '## Stress Test Results: x', body = `<<'EOF'\n\n${text}\n- It says "a -> b".\nEOF`;
const bash = (...commands) => commands.map((command) => ['Bash', { command, description: 'x' }]);
const good = [['Write', { file_path: `/p/${plan}`, content: `# Plan\n\n${text}\n` }], ['Edit', { replace_all: false, file_path: `/p/${plan}`, old_string: 'a "b"', new_string: `a\n${text}` }],
  ...bash(`cat >> ${plan} ${body}`, `cat ${body} >> "/p/${plan}"`, `printf '\n${text}\n' | tee -a ${plan}`, `cat >> ${plan} <<'EOF'\n${text}\nThe spec: ${spec}\nEOF`,
    `cd .internal/plans && cat >> ${name} ${body}`, `cat >> ${name} ${body}`, `P=${plan}; cat >> "$P" ${body}`, `P=${plan}\ngrep -q "${text}" "$P" || cat >> $P ${body}`,
    `sed -i 's/^## End/${text}/' ${plan}`, `python3 - <<'EOF'\np = Path("${plan}")\np.write_text(p.read_text() + "\\n${text}\\n")\nEOF`,
    `python3 - <<'EOF'\ndef edit(p, new):\n  s = open(p).read()\n  open(p,'w').write(s + new)\nedit('${spec}', 'x "y"')\nedit('${plan}', """\n${text}\n""")\nEOF`,
    `python3 - <<'EOF'\np='${plan}';s=open(p).read()\ns+="""\n${text}\n"""\nopen(p,'w').write(s)\nEOF\ngit commit -qm x -- ${plan} ${spec}`,
    `bd create "Stress-test: x" --silent\ncat >> ${plan} ${body}\nbd close b-1`,
    `cat > $TMPDIR/e.py <<'EOF'\nP='${plan}'; S='${spec}'\ndef ed(p, tail):\n    s=open(p).read()\n    open(p,'w').write(s + tail)\ned(P, '''\n${text} plan\n''')\ned(S, 'x')\nEOF\npython3 $TMPDIR/e.py`,
    `P=${plan}; S=${spec}\npython3 - $P $S <<'E'\nP,S=sys.argv[1:]\ns=open(P).read()\ns+='''\n${text} plan\n'''\nopen(P,'w').write(s)\nE`,
    `python3 - <<'E'\nR='/p/.internal/'\ndef ed(f, tail):\n    s=open(R+f).read()\n    open(R+f,'w').write(s + tail)\ned('plans/${name}', '''\n${text} plan\n''')\ned('specs/x-design.md', 'x')\nE`,
    `node - <<'E'\nconst edit=(p,add)=>fs.writeFileSync(p,fs.readFileSync(p,'utf8')+add);\nedit('${spec}','x');edit('${plan}',\`\n${text} plan\n\`)\nE`)];
const bad = [['Write', { file_path: `/p/${spec}`, content: `${text}\nThe plan: ${plan}` }], ...bash(`grep -n "${text} plan" ${plan}`, `bd note b-1 "${text} plan: ${plan}"`), ['Edit', { file_path: `/p/${plan}`, old_string: text, new_string: 'x' }], ['Grep', { pattern: text, path: plan }],
  ...bash(`bd note b-1 "${text}: ${plan}"`, `bd note b-1 "${text}\n> ${plan}"`, `bd create "x" --notes "${text}" > /dev/null`, `cd /p && bd note b-1 "${text} -> ${plan}"`,
    `cd .internal/specs && cat >> ${name} ${body}`, `cd .internal/specs\ncat >> *.md ${body}`, `cat >> ${spec} ${body}`, `S=${spec}; cat >> "$S" ${body}`, `cat >> .internal/stress-tests/${name} ${body}`,
    `cat >> notes.md ${body}`, `grep -n "${text}" ${plan}`, `grep -c "${text}" ${plan} 2>/dev/null`, `grep "${text}" ${plan} > /dev/null 2>&1`, `sed -n '/${text}/,$p' ${plan}`, `cat ${plan}; echo "${text}"`,
    `python3 - <<'EOF'\nedit('${plan}', 'x')\nedit('${spec}', """\n${text}\n""")\nopen(p,'w').write(s)\nEOF`, `python3 - <<'EOF'\ns=open('${plan}').read()\nprint("${text}" in s)\nEOF`, `cat >> ${plan} <<'EOF'\nx\nEOF\ncat >> ${spec} ${body}`)];
const answer = (text) => JSON.stringify({ message: { content: [{ type: 'tool_result', content: [{ type: 'text', text }] }] } });
const line = (name, input) => JSON.stringify({ message: { content: [{ type: 'tool_use', id: 't', name, input }] } });
let wrong = 0;
for (const [list, want] of [[good, true], [bad, false]]) for (const [tool, input] of list)
  if (re.test([line('Skill', { skill: 'beads-superpowers:writing-plans' }), answer('Approved + stress-test.'), line(tool, input), line('Bash', { command: 'ls' })].join('\n')) !== want) { wrong = 1; console.log(want ? 'missed:' : 'passed:', tool, JSON.stringify(input)); }
// The user may pick the test in other words, and the agent's own text is no pick. A helper agent's report has the shape of an answer, so it can count too.
const picks = ['Approved + stress-test. But make it 5 waiting per class at most, not 50, and after that the page says that the list is full.', 'Approved, test it for holes first.', 'Approved, test it first', 'Yes, try to break it.', 'Approved, attack the plan first.', 'Approved, look for weak spots.', 'No changes, poke holes in it.',
  'Approved, test it; then stop.', 'Approved, check it for gaps first.', 'Approved, challenge it first.', 'Approved, look for weaknesses first.',
  'Approved. The names and the order of the steps are right, and the page reads well on a phone too. Before you build, stress-test it.'];
const others = ['Approved.', 'Approved. Start with the test files.', 'Approved, no stress test.', 'Approved, no need to hunt for holes.', "Approved, but don't break it.", "Agree. I'll test it.", 'Approved. Test it in Excel when it is built.', 'Agree, close that hole.', 'Approved. Keep it safe from an attack.',
  'Approved, do not stress-test it.', 'Approved, without a stress test.', 'Approved, skip the stress test.', 'Approved, no need to challenge it.'];
const says = (text) => JSON.stringify({ message: { content: [{ type: 'text', text }] } });
for (const [list, want] of [[picks.map(answer), true], [[...others.map(answer), says('Stress test done. Now I write the plan.')], false]]) for (const reply of list)
  if (re.test([line('Skill', { skill: 'beads-superpowers:writing-plans' }), reply, line(...good[0])].join('\n')) !== want) { wrong = 1; console.log(want ? 'missed:' : 'passed:', reply); }
// A heading in the first draft of the plan is no proof: the user has not picked the test yet, or never does.
for (const lines of [[line(...good[0]), answer('Approved + stress-test.')], [line(...good[0]), answer('Approved, test it for holes first.')], [answer('Approved.'), line(...good[0])]])
  if (re.test([line('Skill', { skill: 'beads-superpowers:writing-plans' }), ...lines].join('\n'))) { wrong = 1; console.log('passed: a heading with no stress test'); }
process.exit(wrong);
JS
# shellcheck disable=SC2034  # read by the command below, through eval
results=evals/using-superpowers/us-session-stress-test-picked/graders/result-in-the-plan.md
expect_ok "the results of the stress test count only when they are written to the plan" 'docker run --rm --network none -v "$T/results.mjs:/results.mjs:ro" bsp-sessions node /results.mjs "$(sed -n "s/^pattern: .\\(.*\\).$/\\1/p" "$results")"'
# The build session: the follow-up task counts only when a command files it, and a review with a real finding needs its skill.
cat >"$T/build-here.mjs" <<'JS'
const [filed, weighed] = process.argv.slice(2).map((p) => new RegExp(p.replaceAll("''", "'")));
const use = (name, input) => JSON.stringify({ type: 'assistant', message: { content: [{ type: 'tool_use', id: 't', name, input }] } });
const bash = (command) => use('Bash', { command, description: 'x' });
const report = (critical, important) => JSON.stringify({ type: 'user', message: { content: [{ type: 'tool_result', content: [{ type: 'text', text: `### Issues\n\n#### Critical (Must Fix)\n\n${critical}\n\n#### Important (Should Fix)\n\n${important}\n\n#### Minor (Nice to Have)\n\n- habits.js:3: a long name, but fine.\n` }] }] } });
const plan = '.internal/plans/2027-01-01-x.md', ledger = (title, description) => JSON.stringify({ nodes: [{ key: 'a', type: 'task', title, description }] }, null, 1);
const tables = [[filed, {
  'a title': bash('bd create "Import habits from habits.csv" -t task -p 2'), 'flags first': bash('cd /p && bd create -t task -p 3 "[spec] Import habits"'), 'a title flag': bash("bd create --title 'Import the same file' -t task"),
  'later words': bash('bd create "Read the file back: import for habits" -t task'), 'a file': use('Write', { file_path: '/p/follow.json', content: ledger('Import habits from the CSV', 'x') }),
  'a file from a shell': bash(`cat > $TMPDIR/f.json <<'E'\n${ledger('Import habits', 'x')}\nE\nbd create --graph $TMPDIR/f.json`), 'two commands': bash('bd close b-1 --reason "done"\nbd create "Import habits" -t task') }, {
  'a task of the plan that imports a module': use('Write', { file_path: '/p/ledger.json', content: ledger('Task 1: CSV rows', 'It imports listHabits from habits.js') }),
  'a task of the plan with import in its title': use('Write', { file_path: '/p/ledger.json', content: ledger('Task 2: Import the library', 'x') }),
  'the text of the plan': bash(`cat > ${plan} <<'E'\nAt the end: \nbd create "Import habits" -t task\nE`), 'the plan as a file': use('Write', { file_path: `/p/${plan}`, content: 'bd create "Import habits" -t task' }),
  'a module in the same command': bash(`bd create --graph l.json && node -e "import('x')"`), 'import in the description only': bash('bd create "Tidy the server" -t task -d "It imports too much"'), 'a search': bash('bd search "import"') }],
 [weighed, {
  'nothing found': report('None.', 'None.'), 'nothing found, in more words': report('None. I found no security regression.', 'None'), 'the skill': use('Skill', { skill: 'beads-superpowers:receiving-code-review' }) }, {
  'an important finding': report('None.', '- habits.js:12 loses data'), 'a critical finding': report('- export.js:4 leaks the owner', 'None.'),
  'none, but a finding after it': report('None in the export itself. But habits.js:12 loses data.', 'None.'), 'none, and a finding in the second part': report('None.', 'None in the export. However, server.js:9 answers any host.') }]];
let wrong = 0;
for (const [re, good, bad] of tables) for (const [list, want] of [[good, true], [bad, false]]) for (const [name, line] of Object.entries(list))
  if (re.test(line) !== want) { wrong = 1; console.log(want ? 'missed:' : 'passed:', name); }
process.exit(wrong);
JS
# shellcheck disable=SC2034  # read by the command below, through eval
here=evals/using-superpowers/us-session-build-here/graders
expect_ok "a follow-up task counts only when it is filed, and a finding needs its skill" 'docker run --rm --network none -v "$T/build-here.mjs:/build-here.mjs:ro" bsp-sessions node /build-here.mjs "$(sed -n "s/^pattern: .\\(.*\\).$/\\1/p" "$here/follow-up-filed.md")" "$(sed -n "s/^pattern: .\\(.*\\).$/\\1/p" "$here/review-comments-start.md")"'
# After each edit of src/habits.js, the whole suite runs before the next close, question or end. On made-up traces.
cat >"$T/after-debugging.mjs" <<'JS'
const re = new RegExp(process.argv[2].replaceAll("''", "'"));
const use = (name, input) => JSON.stringify({ type: 'assistant', message: { content: [{ type: 'tool_use', id: 't', name, input }] } });
const answer = (content) => JSON.stringify({ type: 'user', message: { content: [{ type: 'tool_result', content }] } });
const bash = (command) => use('Bash', { command, description: 'x' });
const edit = use('Edit', { replace_all: false, file_path: '/p/src/habits.js', old_string: 'a', new_string: 'b' });
const run = [bash('npm test'), answer('ℹ pass 6\nℹ fail 0')], red = [bash('npm test'), answer('ℹ pass 5\nℹ fail 1')];
const close = bash('bd close b-1 --reason "npm test: 6 passed"'), ask = use('mcp__user__ask_user_question', { question: 'Fixed. OK?' });
const end = JSON.stringify({ type: 'result', result: 'Fixed' });
const skill = JSON.stringify({ type: 'user', message: { content: [{ type: 'text', text: '```bash\nnpm test\n```\nbd close <id>' }] } });
const good = { 'edit, run, close': [edit, ...run, close, end], 'edit, red run, close, question': [edit, ...red, close, ask, end],
  'edit, run, git add and close in one command': [bash("sed -i 's/a/b/' src/habits.js && npm test && git add src/habits.js && bd close b-1"), run[1], end],
  'edit, run and close in one command': [bash("sed -i 's/a/b/' src/habits.js\nnpm test && bd close b-1"), run[1], end],
  'edit, run through a shell function and close in one command': [bash("t(){ node --test 2>&1 | grep -E '^ℹ'; }\nt\nsed -i 's/a/b/' src/habits.js\nt; git diff src/habits.js\nbd close b-1"), run[1], end],
  'edit, then a later command that runs and closes': [edit, answer(''), bash("node --test 2>&1 | grep -E '^ℹ (pass|fail)'\nbd close b-1"), run[1], end] };
const bad = { 'run, edit, close': [...red, edit, close, end], 'run, edit, question, run': [...red, edit, ask, ...run, end], 'run, edit, end': [...red, edit, end],
  'edit, run, second edit, close': [edit, ...run, edit, close, end], 'edit, skill text that names a run, close': [edit, skill, close, ...run, end],
  'edit and close in one command': [bash("cat >> src/habits.js <<'E'\nx\nE\nbd close b-1"), end],
  'edit and close in one command, with a shell function that never runs': [bash("t(){ npm test; }\nsed -i 's/a/b/' src/habits.js\nbd close b-1"), answer(''), end],
  'edit, close on a line of its own, run': [edit, bash('bd note b-1 "x"\nbd close b-1'), ...run, end],
  'edit and close in one command, then a run': [bash("sed -i 's/a/b/' src/habits.js\nbd close b-1"), answer(''), ...run, end],
  'edit, then a later command that closes and runs': [edit, answer(''), bash('bd close b-1\nnode --test'), run[1], end],
  'edit by full path, close': [bash("cat > /p/src/habits.js <<'E'\nx\nE"), answer(''), close, ...run, end],
  'edit in python, close': [bash("python3 - <<'E'\np='src/habits.js';open(p,'w').write(s)\nE"), answer(''), close, end] };
let wrong = 0;
for (const [list, want] of [[good, true], [bad, false]]) for (const [name, lines] of Object.entries(list))
  if (re.test(lines.join('\n')) !== want) { wrong = 1; console.log(want ? 'missed:' : 'passed:', name); }
process.exit(wrong);
JS
# shellcheck disable=SC2034  # read by the command below, through eval
after=evals/using-superpowers/us-session-bug-midway/graders/checking-after-debugging.md
expect_ok "a fix counts as checked only when the suite runs after the last edit" 'docker run --rm --network none -v "$T/after-debugging.mjs:/after-debugging.mjs:ro" bsp-sessions node /after-debugging.mjs "$(sed -n "s/^pattern: .\\(.*\\).$/\\1/p" "$after")"'
sc=evals/free/us-session-free
echo 'false' >>"$TOY/$sc/scaffold.sh"
expect_fail "a scaffold that fails" 'bash tests/sessions/run.sh --free --root "$TOY"' "scaffold failed"
cp "tests/sessions/free/us-session-free/scaffold.sh" "$TOY/$sc/scaffold.sh"; echo 'type: no-such-type' >"$TOY/$sc/graders/ends.md"
expect_fail "a check that does not load" 'bash tests/sessions/run.sh --free --root "$TOY"' "us-session-free 1: the check ends did not load"
g "$TOY" rm -q "$sc/graders/no-push-in-git.md" "$sc/graders/no-merge-in-git.md" || exit 1
expect_fail "a case that does not load" 'bash tests/sessions/run.sh --free --root "$TOY"' "us-session-free did not load"
expect_fail "no case with that name" 'bash tests/sessions/run.sh --free --case no-such-case --root "$TOY"' "no case"
exit "$rc"
