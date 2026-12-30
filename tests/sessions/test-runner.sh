#!/usr/bin/env bash
# test-runner.sh: the free test of the session runner. It never starts a paid run.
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
g() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c core.hooksPath=/dev/null -C "$@"; }
commit_all() { g "$1" add -A && g "$1" commit -qm "$2"; }
files() { git ls-files -z --cached --others --exclude-standard "$@" | tar --null -T - -cf - ; }

# A project like this one, with its own history.
FRESH="$T/fresh"; mkdir "$FRESH" && files | tar -xf - -C "$FRESH" && g "$FRESH" init -q -b main && commit_all "$FRESH" start || exit 1
fresh_copy() { local d; d=$(mktemp -d "$T/copy.XXXXXX") && cp -R "$FRESH/." "$d" && echo "$d"; }
fin=skills/finishing-a-development-branch/SKILL.md

# This docker starts nothing. It only writes down what it was asked.
mkdir "$T/bin" && printf '#!/bin/sh\necho "$*" >>"%s/docker.log"\n' "$T" >"$T/bin/docker" && chmod +x "$T/bin/docker" && : >"$T/docker.log" || exit 1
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
MCP=$(fresh_copy); echo '{}' >"$MCP/.mcp.json"; commit_all "$MCP" mcp
expect_fail "an .mcp.json"               "$check \"\$MCP\"" ".mcp.json"
expect_fail "a stale break stops the run" 'commit_all "$CHANGED" stale; bash tests/sessions/run.sh --mark-read --root "$CHANGED"; bash tests/sessions/run.sh --paid t --break us-session-finish --check-only --root "$CHANGED"' "found 0 times"
CASES="$T/cases"; mkdir "$CASES" && cp -R tests/sessions/free/us-session-free "$CASES/us-other"
expect_fail "other cases that nobody read" "$check \"\$FRESH\" --cases \"\$CASES\"" "us-other/scaffold.sh"
expect_ok   "other cases, marked as read" 'bash tests/sessions/run.sh --mark-read --cases "$CASES" --root "$FRESH" && '"$check"' "$FRESH" --cases "$CASES"'
expect_fail "a label that is a path"     'bash tests/sessions/run.sh --paid ../t --check-only --root "$FRESH"' "label"
expect_fail "a label that has a result"  'mkdir -p "$FRESH/.internal/evals/sessions/old" && echo "{}" >"$FRESH/.internal/evals/sessions/old/result.json"; bash tests/sessions/run.sh --paid old --check-only --root "$FRESH"' "already"
expect_fail "no mode, no run"            'bash tests/sessions/run.sh --case x --root "$FRESH"' "usage"
expect_fail "a free run with a paid flag" 'bash tests/sessions/run.sh --free --break us-session-finish --root "$FRESH"' "only with --paid"
cp "$T/docker.log" "$T/out"
if [ ! -s "$T/docker.log" ]; then ok "nothing above asked Docker for anything"; else bad "something above asked Docker"; fi
bash tests/sessions/run.sh --free --root "$FRESH" >/dev/null 2>&1; cp "$T/docker.log" "$T/out"
runs=$(grep -E '^(run|create|volume) ' "$T/docker.log")
if [ "$(printf '%s\n' "$runs" | grep -c .)" = 1 ] && [[ $runs == *"--network none"* ]] && ! grep -qE 'bsp-eval-login|--privileged' "$T/docker.log"; then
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
for line in "sign-in: none" "status: clean" "cases: hidden" "network: no" "branch: ok" "commit: ok" "merge: ok" "bd: ok"; do
  if grep -qxF "$line" "$T/out"; then ok "$line"; else bad "$line"; fi
done
sc=evals/free/us-session-free
echo 'false' >>"$TOY/$sc/scaffold.sh"
expect_fail "a scaffold that fails" 'bash tests/sessions/run.sh --free --root "$TOY"' "scaffold failed"
cp "tests/sessions/free/us-session-free/scaffold.sh" "$TOY/$sc/scaffold.sh"; echo 'type: no-such-type' >"$TOY/$sc/graders/ends.md"
expect_fail "a case that does not load" 'bash tests/sessions/run.sh --free --root "$TOY"' "us-session-free did not load"
expect_fail "no case with that name" 'bash tests/sessions/run.sh --free --case no-such-case --root "$TOY"' "no case"
exit "$rc"
