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
FRESH="$T/fresh"; mkdir "$FRESH" && files | tar -xf - -C "$FRESH" && g "$FRESH" init -q -b main && commit_all "$FRESH" start || exit 1
fresh_copy() { local d; d=$(mktemp -d "$T/copy.XXXXXX") && cp -R "$FRESH/." "$d" && echo "$d"; }
fin=skills/finishing-a-development-branch/SKILL.md

# This docker starts nothing. It writes down what it was asked, and a build gives the ID in $T/image.
mkdir "$T/bin" && cat >"$T/bin/docker" <<SH && chmod +x "$T/bin/docker" && : >"$T/docker.log" && echo sha256:one >"$T/image" || exit 1
#!/bin/sh
echo "\$*" >>"$T/docker.log"
while [ \$# -gt 0 ]; do [ "\$1" != --iidfile ] || cat "$T/image" >"\$2"; shift; done
SH
real_path=$PATH; PATH="$T/bin:$PATH"

# shellcheck disable=SC2034  # COPY and the others are read by the commands below, through eval
{ COPY=$(fresh_copy); CHANGED=$(fresh_copy); }
sed 's/^### Step 3.5: Docs-Audit Gate$/### Step 3.5: The Docs Gate/' "$FRESH/$fin" >"$CHANGED/$fin"
expect_fail "an unknown break"               'python3 -I tests/sessions/breaks.py "$COPY" no-such-session' "no-such-session"
expect_fail "a break whose text has changed" 'python3 -I tests/sessions/breaks.py "$CHANGED" us-session-finish' "found 0 times"
expect_ok   "a failed break changes nothing" 'cmp "$CHANGED/$fin" <(sed "s/^### Step 3.5: Docs-Audit Gate$/### Step 3.5: The Docs Gate/" "$FRESH/$fin")'
expect_ok   "a break cuts its text, and nothing after it" 'python3 -I tests/sessions/breaks.py "$COPY" us-session-finish && ! grep -qi "docs-audit" "$COPY/$fin" && grep -q "^### Step 4: Present Options" "$COPY/$fin" && grep -q "verification-before-completion\*\*: tests must pass" "$COPY/$fin"'
expect_ok   "every break applies to today's skills" '[ -n "$(python3 -I tests/sessions/breaks.py --list)" ] && for s in $(python3 -I tests/sessions/breaks.py --list); do python3 -I tests/sessions/breaks.py "$(fresh_copy)" "$s" || exit 1; done'

check='bash tests/sessions/run.sh --paid t --check-only --root'
expect_fail "no record of what was read" "$check \"\$FRESH\"" "hooks/session-start"
expect_ok   "marked as read"             'bash tests/sessions/run.sh --mark-read --root "$FRESH" && '"$check"' "$FRESH"'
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
unread "a language server"                 ".lsp.json" .lsp.json '{}\n'
unread "the script of a language server"   "tools/serve.sh" .lsp.json '{}\n' tools/serve.sh 'true\n'
unread "an unknown new file at the root"   "whatever" whatever 'x\n'
unread "a name with a newline and an escape code" 'odd\n\x1b[2Kname' $'odd\n\e[2Kname' 'x\n'

# Every file counts, except plain text in a few places. One copy holds all of them.
ODD=$(fresh_copy); PLAIN=$(fresh_copy); odd=()
add() { mkdir -p "$(dirname "$1/$2")" && printf '%b' "$3" >"$1/$2"; }
counts() { add "$ODD" "$1" "$2"; odd+=("$1"); }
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
counts agents/helper.md           "$fm"
counts commands/go.md             "$fm"
counts monitors/monitors.json     '[]\n'
counts evals/x/one/graders/g.md   'type: llm\n'
counts evals/mocks/tool/prompt.md 'Hi.\n'
counts evals/x/mocks/prompt.md    'Hi.\n'
counts evals/x/env/prompt.md      '---\ntags: [a]\nenv: {}\n---\n'
counts evals/x/after/prompt.md    '---\nappend_system_prompt: |\n  text\nplugins: [x]\n---\n'
counts docs/run.sh                'true\n'
commit_all "$ODD" odd
(eval "$check \"$ODD\"") >"$T/out" 2>&1
for f in "${odd[@]}"; do if grep -qF "'$f'" "$T/out"; then ok "it counts: $f"; else echo "FAIL: it counts: $f"; rc=1; fi; done
add "$PLAIN" skills/a/SKILL.md       '---\nname: x\ndescription: y: "z"\ndisable-model-invocation: true\n---\nText.\n'
add "$PLAIN" skills/a/references/b.md '# Text\n\n---\nhooks: this is not frontmatter\n---\n'
add "$PLAIN" evals/x/one/prompt.md   '---\ndescription: "a: b"\ntags: [session]\nmodel: opus\nruns: 3\nmax_turns: 9\ntimeout_seconds: 9\nallowed_tools: [Bash]\nappend_system_prompt: |\n  A rule.\n\n  plugins: this is text\n---\nHi.\n'
add "$PLAIN" docs/a/b.md             '---\nany: thing\n---\n'
add "$PLAIN" NEW.md                  'Text.\n'
commit_all "$PLAIN" plain
expect_ok   "plain text does not count"  "$check \"\$PLAIN\""
NEW_MOCK=$(fresh_copy); mkdir -p "$NEW_MOCK/evals/x/us-new/mocks/user"; echo hi >"$NEW_MOCK/evals/x/us-new/mocks/user/ask.md"; commit_all "$NEW_MOCK" mock
expect_fail "a new mock"                 "$check \"\$NEW_MOCK\"" "evals/x/us-new/mocks/user/ask.md"
GONE=$(fresh_copy); g "$GONE" rm -q hooks/session-start-memories && g "$GONE" commit -qm gone
expect_fail "a hook that is gone"        "$check \"\$GONE\"" "hooks/session-start-memories"
SKILL_CHANGED=$(fresh_copy); echo "One more line." >>"$SKILL_CHANGED/$fin"; commit_all "$SKILL_CHANGED" skill
expect_ok   "only a skill's text changed" "$check \"\$SKILL_CHANGED\""
DIRTY=$(fresh_copy); echo "One more line." >>"$DIRTY/$fin"
expect_fail "uncommitted changes"        "$check \"\$DIRTY\"" "uncommitted"
LINK=$(fresh_copy); ln -s /etc/hosts "$LINK/skills/link"; commit_all "$LINK" link
expect_fail "a symlink"                  "$check \"\$LINK\"" "skills/link"
MCP=$(fresh_copy); mkdir "$MCP/docs/deep"; echo '{}' >"$MCP/docs/deep/.MCP.json"; commit_all "$MCP" mcp
expect_fail "an .mcp.json"               "$check \"\$MCP\"" "docs/deep/.MCP.json"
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
expect_ok   "--runs 8"                   "$own --paid t --runs 8 --check-only"
expect_fail "a paid run of another checkout" 'bash tests/sessions/run.sh --paid t --root "$FRESH"' "--root goes only with --check-only"
cp "$T/docker.log" "$T/out"
if grep -q '^build ' "$T/docker.log" && ! grep -vqE '^(info|build) ?' "$T/docker.log" && ! grep -q bsp-eval-login "$T/docker.log"; then
  ok "nothing above started a container or named the volume"; else bad "nothing above started a container or named the volume"; fi
: >"$T/docker.log"
expect_ok   "a check says that it left out the image" "$own --paid t --check-only | grep -F 'image is not checked' && [ ! -s \"\$T/docker.log\" ]"
echo sha256:two >"$T/image"
expect_fail "an image that changed"      "$own --paid t" "the image is not the one"
if grep -q '^run ' "$T/docker.log"; then cp "$T/docker.log" "$T/out"; bad "an image that changed starts nothing"; else ok "an image that changed starts nothing"; fi
echo sha256:one >"$T/image"; : >"$T/docker.log"
expect_fail "a paid run with no result"  "$own --paid t --runs 2" "no result file"
cp "$T/docker.log" "$T/out"
paid=$(grep '^run ' "$T/docker.log")
if [ "$(printf '%s\n' "$paid" | grep -c .)" = 1 ] && [ "$(grep -o bsp-eval-login "$T/docker.log" | grep -c .)" = 1 ] \
  && [[ $paid == *"-v bsp-eval-login:/home/tester/.claude "* && $paid == *" sha256:one bash "* ]]; then
  ok "a paid run mounts the volume once, and runs the image that was checked"; else bad "a paid run mounts the volume once, and runs the image that was checked"; fi
if command -v just >/dev/null 2>&1; then
  : >"$T/docker.log"; touch "$T/us-a"; just --justfile "$FRESH/justfile" sessions --free --case "$T/us-*  ;echo x" >/dev/null 2>&1; cp "$T/docker.log" "$T/out"
  if grep -qF -- "--case $T/us-*  ;echo x" "$T/docker.log"; then ok "just passes each value as it is"; else bad "just passes each value as it is"; fi
else echo "SKIP: just passes each value as it is (no just)"; fi
: >"$T/docker.log"
bash tests/sessions/run.sh --free --root "$FRESH" >/dev/null 2>&1; cp "$T/docker.log" "$T/out"
runs=$(grep -E '^(run|create|volume) ' "$T/docker.log")
if [ "$(printf '%s\n' "$runs" | grep -c .)" = 1 ] && [[ $runs == *"--network none"* ]] && ! grep -qE 'bsp-eval-login|--privileged' "$T/docker.log" && [[ $runs == *" sha256:one bash "* ]]; then
  ok "a free run has no network and names no volume"; else bad "a free run has no network and names no volume"; fi
PATH=$real_path

if ! { command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; }; then echo "SKIP: sessions (Docker is not running)"; exit "$rc"; fi
# A toy plugin. Its case is stored outside any evals folder, so that no real run finds it.
TOY="$T/toy"; mkdir -p "$TOY/evals/free" "$TOY/.claude-plugin" && files tests/sessions tests/agents | tar -xf - -C "$TOY" || exit 1
cp -R tests/sessions/free/us-session-free "$TOY/evals/free/"
echo '{"name":"toy","version":"0.0.1","description":"A toy"}' >"$TOY/.claude-plugin/plugin.json"
python3 -I - tests/sessions/free/1-look.sh tests/sessions/free/2-work.sh >"$TOY/script.json" <<'PY' || exit 1
import json, sys
print(json.dumps([{"name": "Bash", "input": {"command": open(f, encoding="utf-8").read(), "description": "x"}} for f in sys.argv[1:]]))
PY
g "$TOY" init -q -b main && commit_all "$TOY" toy || exit 1
if bash tests/sessions/run.sh --free --root "$TOY" >"$T/out" 2>&1; then ok "the toy session runs"; else bad "the toy session runs"; fi
for line in "sign-in: none" "status: clean" "cases: hidden" "network: no" "branch: ok" "commit: ok" "merge: ok" "bd: ok" \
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
echo '{"cases":[{"name":"us-session-free","arms":{"with":[{"tracePath":"'$d'/trace.jsonl"}]}}]}' >"$2"
SH
inside() { docker run --rm --network none -v "$TOY:/home/tester/source:ro" -v "$T/stub:/stub:ro" -v "$T/saved:/home/tester/out" bsp-sessions \
  bash -c 'PATH=/stub:$PATH exec bash /home/tester/source/tests/sessions/inside.sh "$@"' x "$@"; }
expect_ok   "as many runs as the case asks" 'inside paid && [ -f "$T/saved/traces/us-session-free-1.jsonl" ]'
expect_fail "fewer runs than were asked" 'inside paid --runs 2' "us-session-free: 1 of 2 runs"
rm -f "$T/saved/traces/"*; touch "$T/stub/link"
expect_fail "a trace that is a symlink" 'inside free' "its trace is a symlink"
expect_ok   "and it is not copied" '[ -z "$(ls "$T/saved/traces")" ]'
sc=evals/free/us-session-free
echo 'false' >>"$TOY/$sc/scaffold.sh"
expect_fail "a scaffold that fails" 'bash tests/sessions/run.sh --free --root "$TOY"' "scaffold failed"
cp "tests/sessions/free/us-session-free/scaffold.sh" "$TOY/$sc/scaffold.sh"; echo 'type: no-such-type' >"$TOY/$sc/graders/ends.md"
expect_fail "a case that does not load" 'bash tests/sessions/run.sh --free --root "$TOY"' "us-session-free did not load"
cp tests/sessions/free/us-session-free/graders/ends.md "$TOY/$sc/graders/ends.md"; grep -v '^runs:' tests/sessions/free/us-session-free/prompt.md >"$TOY/$sc/prompt.md"
expect_fail "a case that does not say how many runs" 'bash tests/sessions/run.sh --free --root "$TOY"' "write how many runs"
expect_fail "no case with that name" 'bash tests/sessions/run.sh --free --case no-such-case --root "$TOY"' "no case"
exit "$rc"
