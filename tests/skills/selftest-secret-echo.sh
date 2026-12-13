#!/usr/bin/env bash
# Guard-the-guards for check-secret-echo.sh. Stage a synthetic fixture tree,
# confirm the guard PASSES the clean controls (including the presence-only
# idioms ${NAME:-} and grep -q, which must never be flagged), then apply one
# mutation per rule and confirm it FAILS each time, naming that rule's id.
# Also covers hooks/, an empty tree, the no-ROOT git ls-files path, and a
# failing git ls-files. Fixture text uses placeholder names only - no
# real-token-shaped literals.
# The guard runs under "$BASH", the bash running this selftest, so `/bin/bash <this file>` tests
# the guard on stock macOS bash 3.2 (2f4ml.30 review).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GUARD="$ROOT/scripts/check-secret-echo.sh"
fails=0

FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT

stage() {  # rebuild a pristine fixture holding the clean controls
  rm -rf "$FIX"; FIX="$(mktemp -d)"
  mkdir -p "$FIX/skills/x" "$FIX/hooks"
  : > "$FIX/hooks/h"
  cat > "$FIX/skills/x/SKILL.md" <<'MD'
# x

[ -n "${IDENTITY:-}" ] && echo "IDENTITY: SET" || echo "IDENTITY: UNSET"
env | grep -q '^IDENTITY=' && echo "IDENTITY in environment" || echo "IDENTITY not in environment"
env | grep -q FOO
gh auth status --hostname github.com >/dev/null 2>&1
gh auth status >/dev/null 2>&1
gh api --hostname github.com user --jq .login
never print the token
gh stores credentials in hosts.yml under the gh config dir
gh auth status 2>&1 && ls -t
gh auth status && echo -t
gh auth status |& tee -t
gh auth status; git log -t
gh auth status -ht
gh auth status --active
gh auth login --with-token < token.txt
gh auth status \\
--show-token
gh auth status |& tee "-t"
gh auth status && echo "-t"
git credential approve
MD
}
mutate() { printf '%s\n' "$1" >> "$FIX/${2:-skills/x/SKILL.md}"; }
rule() { printf '^SECRET-ECHO: .*:[0-9]+: %s$' "$1"; }  # output line naming a rule id

expect_pass() {  # label [cmd...]   (default cmd: guard on $FIX)
  local label="$1"; shift
  [ $# -gt 0 ] || set -- "$BASH" "$GUARD" "$FIX"
  if "$@" >/dev/null 2>&1; then
    echo "OK   clean fixture passes: $label"
  else
    echo "SELFTEST FAIL: clean fixture should pass but failed: $label"; fails=1
  fi
}
expect_fail() {  # label output-regex [cmd...]   (default cmd: guard on $FIX)
  local label="$1" want="$2" out; shift 2
  [ $# -gt 0 ] || set -- "$BASH" "$GUARD" "$FIX"
  if out="$("$@" 2>&1)"; then
    echo "SELFTEST FAIL: mutation NOT caught: $label"; fails=1
  elif ! grep -Eq -- "$want" < <(printf '%s\n' "$out"); then
    echo "SELFTEST FAIL: caught, but output lacks /$want/: $label"; fails=1
  else
    echo "OK   mutation caught: $label"
  fi
}

# Batched mutation cases: every case_fail/case_pass is appended (blank-line separated) to ONE fixture
# and the guard runs once; each case is judged on its own line range (one rule id for case_fail).
CASE_SPEC=()   # want|rule|label  (text kept in CASE_TEXT, same index)
CASE_TEXT=()
case_fail() { CASE_SPEC+=("fail|$1|$2"); CASE_TEXT+=("$3"); }  # rule label text
case_pass() { CASE_SPEC+=("pass||$1"); CASE_TEXT+=("$2"); }    # label text
run_cases() {
  local i start n cur out
  stage; cur="$(wc -l < "$FIX/skills/x/SKILL.md")"; : > "$FIX/spec"
  for i in "${!CASE_SPEC[@]}"; do
    printf '\n%s\n' "${CASE_TEXT[$i]}" >> "$FIX/skills/x/SKILL.md"
    n="$(printf '%s\n' "${CASE_TEXT[$i]}" | wc -l)"; start=$((cur + 2)); cur=$((cur + 1 + n))
    printf '%s|%s|%s\n' "$start" "$((start + n - 1))" "${CASE_SPEC[$i]}" >> "$FIX/spec"
  done
  "$BASH" "$GUARD" "$FIX" 2>&1 | sed -n 's/^SECRET-ECHO: [^:]*:\([0-9]*\): \(.*\)$/\1 \2/p' > "$FIX/hits"
  out="$(awk -F'|' -v hits="$FIX/hits" '
    BEGIN { while ((getline l < hits) > 0) { split(l, a, " "); h[++nh] = a[1]; r[nh] = a[2] } }
    { any = 0; rule = 0
      for (j = 1; j <= nh; j++) if (h[j] >= $1 && h[j] <= $2) { any = 1; if (r[j] == $4) rule = 1 }
      if ($3 == "pass") print (any ? "SELFTEST FAIL: clean fixture should pass but failed: " : "OK   clean fixture passes: ") $5
      else if (!any) print "SELFTEST FAIL: mutation NOT caught: " $5
      else if (!rule) print "SELFTEST FAIL: caught, but output lacks rule " $4 ": " $5
      else print "OK   mutation caught: " $5 }' "$FIX/spec")"
  printf '%s\n' "$out"
  case "$out" in *"SELFTEST FAIL"*) fails=1 ;; esac
}

stage
expect_pass "clean"

case_fail env-grep "env-grep" 'env | grep TOKEN'
case_fail env-grep "env-grep (-q exempts its own segment only)" 'env | grep -q X; env | grep TOKEN'
case_pass "env-grep: -c prints a match count only (2f4ml.21.6)" 'env | grep -c X'
case_pass "env-grep: -cE prints a match count only" "env | grep -cE '^BEADS_(DIR|DB)'"
case_fail env-grep "env-grep (-E alone prints matching lines)" 'env | grep -E TOKEN'
case_fail env-grep "env-grep (-o prints the matched text)" 'env | grep -o TOKEN'
case_fail env-grep "env-grep (-ec is -e with pattern c: prints lines; 2f4ml.33)" 'env | grep -ec X'
case_fail env-grep "env-grep (-fc reads patterns from file c: prints lines)" 'env | grep -fc f'
case_fail env-grep "env-grep (-eq is -e with pattern q: prints lines)" 'env | grep -eq X'
case_fail env-grep "env-grep (-isecret is -i -s -e cret: prints lines)" 'env | grep -isecret'
case_fail env-grep "env-grep (ugrep -tc: file type c, prints lines)" 'env | grep -tc X'
case_fail env-grep "env-grep (ugrep -Mc: file magic c, prints lines)" 'env | grep -Mc X'
case_fail env-grep "env-grep (ugrep -Nq -e: negative pattern q, prints lines)" 'env | grep -Nq -e X'
case_fail env-grep "env-grep (ugrep -Oc: extension c, prints lines)" 'env | grep -Oc X'
case_fail env-grep "env-grep (ugrep -gc: glob c, prints lines)" 'env | grep -gc X'
case_fail env-grep "env-grep (-Qc: a letter outside the no-argument allowlist stays flagged)" 'env | grep -Qc X'
case_pass "env-grep: -Fc counts" 'env | grep -Fc X'
case_pass "env-grep: -Eqi is quiet" "env | grep -Eqi '^x'"
case_fail printenv "printenv" 'printenv'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail value-fallback "value-fallback (echo)" 'echo "${API_KEY:-none}"'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail value-fallback "value-fallback (no echo)" 'curl -H "X-Api: ${API_KEY:-none}" https://example.invalid'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail echo-secret "echo-secret" 'echo "$DB_PASS"'
case_fail gh-token "gh-token (gh auth token)" 'gh auth token'
case_fail gh-token "gh-token (status -t)" 'gh auth status -t'
case_fail gh-token "gh-token (status --show-token)" 'gh auth status --show-token'
case_fail gh-token "gh-token (status --hostname -t)" 'gh auth status --hostname github.com -t'
case_fail gh-token "gh-token (after &&)" 'true && gh auth token'
case_fail gh-token "gh-token (gh auth status 2>&1 -t)" 'gh auth status 2>&1 -t'
case_fail gh-token "gh-token (gh auth status 2>&1 --show-token)" 'gh auth status 2>&1 --show-token'
case_fail gh-token "gh-token (gh auth status &>/dev/null -t)" 'gh auth status &>/dev/null -t'
case_fail gh-token "gh-token (gh auth status -ta)" 'gh auth status -ta'
case_fail gh-token "gh-token (gh auth git-credential get)" 'gh auth git-credential get'
case_fail gh-token "gh-token (git credential fill)" 'git credential fill'
case_fail gh-token "gh-token (gh config get oauth_token)" 'gh config get oauth_token'
case_fail gh-token "gh-token (gh config get -h github.com oauth_token)" 'gh config get -h github.com oauth_token'
case_fail gh-token "gh-token (gh config get oauth_token --host github.com)" 'gh config get oauth_token --host github.com'
case_fail gh-token "gh-token (cat ~/.config/gh/hosts.yml)" 'cat ~/.config/gh/hosts.yml'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail gh-token "gh-token (cat XDG hosts.yml)" 'cat "$XDG_CONFIG_HOME/gh/hosts.yml"'
case_fail gh-token "gh-token (gh -R x auth token)" 'gh -R x auth token'
case_fail gh-token "gh-token (gh auth --hostname x token)" 'gh auth --hostname x token'
case_fail gh-token "gh-token (split across 2 lines)" $'gh auth status --hostname github.com \\\n  --show-token'
case_fail gh-token "gh-token (split across 3 lines)" $'gh auth status \\\n  --hostname github.com \\\n  -t'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail echo-secret "echo-secret (split across lines)" $'echo \\\n  "$DB_PASS"'
case_fail env-grep "env-grep (split across lines)" $'env \\\n  | grep TOKEN'
case_pass "continuation of a clean command stays clean" $'gh auth status \\\n  >/dev/null'
case_fail printenv "printenv mid-word split" $'printen\\\nv'
case_fail gh-token "gh-token (tok\ en split)" $'gh auth tok\\\nen'
case_fail gh-token "gh-token (gh au\ th split)" $'gh au\\\nth token'
case_fail gh-token "gh-token (-\ t split)" $'gh auth status -\\\nt'
case_fail gh-token "gh-token (--show-\ token split)" $'gh auth status --show-\\\ntoken'
case_fail gh-token "gh-token (git -C credential)" 'git -C . credential fill'
case_fail gh-token "gh-token (git -c credential)" 'git -c credential.helper= credential fill'
case_fail gh-token "gh-token (credential-manager-core)" 'git credential-manager-core get'
case_fail gh-token "gh-token (git-credential-osxkeychain)" 'git-credential-osxkeychain get'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail gh-token "gh-token (GH_CONFIG_DIR hosts.yml)" 'cat "$GH_CONFIG_DIR/hosts.yml"'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail gh-token "gh-token (braced GH_CONFIG_DIR)" 'cat ${GH_CONFIG_DIR}/hosts.yml'
case_fail gh-token "gh-token (rg hosts.yml)" 'rg oauth_token ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (head hosts.yml)" 'head ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token ($ prompt cat hosts.yml)" '$ cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (after ; cat hosts.yml)" 'true; cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (quoted -t)" 'gh auth status "-t"'
case_fail gh-token "gh-token (quoted --show-token)" 'gh auth status '\''--show-token'\'''
case_fail gh-token "gh-token (quoted token)" 'gh auth "token"'
case_fail gh-token "gh-token (quoted auth)" 'gh "auth" token'
case_fail gh-token "gh-token (2>&1 quoted -t)" 'gh auth status 2>&1 "-t"'
case_fail gh-token "gh-token (quoted oauth_token)" 'gh config get "oauth_token"'
case_fail gh-token "gh-token (>| redirect)" 'gh auth status >| out -t'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail echo-secret "echo-secret (mid-word split)" $'echo "${GH_TO\\\nKEN}"'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail echo-secret "echo-secret (mid-name split)" $'echo "$GH_\\\nTOKEN"'
case_fail gh-token "gh-token (sudo cat ~/.config/gh/hosts.yml)" 'sudo cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (command cat ~/.config/gh/hosts.yml)" 'command cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (exec cat ~/.config/gh/hosts.yml)" 'exec cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (time cat ~/.config/gh/hosts.yml)" 'time cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (x; sudo -u me cat ~/.config/gh/hosts.yml)" 'x; sudo -u me cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (bash -c cat ~/.config/gh/hosts.yml)" 'bash -c '\''cat ~/.config/gh/hosts.yml'\'''
case_fail gh-token "gh-token (sh -c cat ~/.config/gh/hosts.yml)" 'sh -c "cat ~/.config/gh/hosts.yml"'
case_fail gh-token "gh-token (ssh host cat ~/.config/gh/hosts.yml)" 'ssh host '\''cat ~/.config/gh/hosts.yml'\'''
case_fail gh-token "gh-token (su -c cat ~/.config/gh/hosts.yml)" 'su -c '\''cat ~/.config/gh/hosts.yml'\'''
case_fail gh-token "gh-token (1. cat ~/.config/gh/hosts.yml)" '1. cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (- cat ~/.config/gh/hosts.yml)" '- cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (> cat ~/.config/gh/hosts.yml)" '> cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (/bin/cat ~/.config/gh/hosts.yml)" '/bin/cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (cat ~/.config/gh/hosts.yml)" '\cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (x=1 cat ~/.config/gh/hosts.yml)" 'x=1 cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (env cat ~/.config/gh/hosts.yml)" 'env cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (nice cat ~/.config/gh/hosts.yml)" 'nice cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (timeout 5 cat ~/.config/gh/hosts.yml)" 'timeout 5 cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (stdbuf -o0 cat ~/.config/gh/hosts.yml)" 'stdbuf -o0 cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (doas cat ~/.config/gh/hosts.yml)" 'doas cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (watch cat ~/.config/gh/hosts.yml)" 'watch cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (docker exec box cat /root/.config/gh/hosts.yml)" 'docker exec box cat /root/.config/gh/hosts.yml'
case_fail gh-token "gh-token ({ cat ~/.config/gh/hosts.yml; })" '{ cat ~/.config/gh/hosts.yml; }'
case_fail gh-token "gh-token (! cat ~/.config/gh/hosts.yml)" '! cat ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (if cat ~/.config/gh/hosts.yml; then :; fi)" 'if cat ~/.config/gh/hosts.yml; then :; fi'
case_fail gh-token "gh-token (until cat ~/.config/gh/hosts.yml; do :; done)" 'until cat ~/.config/gh/hosts.yml; do :; done'
case_fail gh-token "gh-token (sudo head ~/.config/gh/hosts.yml)" 'sudo head ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (/bin/head ~/.config/gh/hosts.yml)" '/bin/head ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (head ~/.config/gh/hosts.yml)" '\head ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (x=1 head ~/.config/gh/hosts.yml)" 'x=1 head ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (bash -c head ~/.config/gh/hosts.yml)" 'bash -c '\''head ~/.config/gh/hosts.yml'\'''
case_fail gh-token "gh-token (1. less ~/.config/gh/hosts.yml)" '1. less ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (- tail -n 3 ~/.config/gh/hosts.yml)" '- tail -n 3 ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (ssh host more ~/.config/gh/hosts.yml)" 'ssh host '\''more ~/.config/gh/hosts.yml'\'''
case_fail gh-token "gh-token (grep -r oauth_token ~/.config/gh)" 'grep -r oauth_token ~/.config/gh'
case_fail gh-token "gh-token (rg oauth_token ~/.config/gh)" 'rg oauth_token ~/.config/gh'
case_fail gh-token "gh-token (rg oauth_token GH_CONFIG_DIR dir)" 'rg oauth_token "$GH_CONFIG_DIR"'
case_fail gh-token "gh-token (find ~/.config/gh -name hosts.yml -exec cat {} +)" 'find ~/.config/gh -name hosts.yml -exec cat {} +'
case_fail gh-token "gh-token (find ~/.config/gh -type f -exec cat {} +)" 'find ~/.config/gh -type f -exec cat {} +'
case_fail gh-token "gh-token (cat ~/.config/gh//hosts.yml)" 'cat ~/.config/gh//hosts.yml'
case_fail gh-token "gh-token (cat ~/.config/gh/./hosts.yml)" 'cat ~/.config/gh/./hosts.yml'
case_fail gh-token "gh-token (dd if=~/.config/gh/hosts.yml)" 'dd if=~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (diff ~/.config/gh/hosts.yml /dev/null)" 'diff ~/.config/gh/hosts.yml /dev/null'
case_fail gh-token "gh-token (paste ~/.config/gh/hosts.yml)" 'paste ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (pr ~/.config/gh/hosts.yml)" 'pr ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (fold ~/.config/gh/hosts.yml)" 'fold ~/.config/gh/hosts.yml'
case_fail gh-token "gh-token (column -t ~/.config/gh/hosts.yml)" 'column -t ~/.config/gh/hosts.yml'
case_pass "prose: more ... hosts.yml" 'See more about gh/hosts.yml in the gh docs.'
case_pass "prose: head of hosts.yml" 'At the head of ~/.config/gh/hosts.yml is the host key.'
case_pass "prose: tail of the gh config dir" 'The tail of ~/.config/gh is where credentials live.'
case_pass "ls of the gh config dir is not a read" 'ls ~/.config/gh'
case_fail gh-token "gh-token (find ~/.config/gh -type f | xargs cat)" 'find ~/.config/gh -type f | xargs cat'
case_fail gh-token "gh-token (find ~/.config/gh -type f -execdir cat () +)" 'find ~/.config/gh -type f -execdir cat {} +'
case_fail gh-token "gh-token (find ~/.config/gh -exec /bin/cat () +)" 'find ~/.config/gh -exec /bin/cat {} +'
case_fail gh-token "gh-token (find ~/.config/gh -ok cat ())" 'find ~/.config/gh -ok cat {} ;'
case_fail gh-token "gh-token (find ~/.config/gh -exec less () +)" 'find ~/.config/gh -exec less {} +'
case_fail gh-token "gh-token (find ~/.config -name hosts.yml -exec cat () +)" 'find ~/.config -name hosts.yml -exec cat {} +'
case_fail gh-token "gh-token (cat ~/.config/gh/*.yml)" 'cat ~/.config/gh/*.yml'
case_fail gh-token "gh-token (cat ~/.config/gh/(hosts,config).yml)" 'cat ~/.config/gh/{hosts,config}.yml'
case_fail gh-token "gh-token (find ~/.config/gh -type f | xargs head)" 'find ~/.config/gh -type f | xargs head'
case_fail env-dump "env-dump" 'env | sort'
# Any pipe from a bare env dump leaks except a presence-only grep directly after it (2f4ml.30):
# cut/awk/sed print continuation lines of multi-line values. Fenced lines and inline code spans.
case_fail env-dump "env-dump (env piped to cut, fenced block)" $'```bash\nenv | cut -d= -f1\n```'
case_fail env-dump "env-dump (env piped to cut, inline code span)" 'Run `env | cut -d= -f1` to list names.'
case_fail env-dump "env-dump (double-backtick inline span)" 'Run ``env | cut -d= -f1`` to list names.'
case_fail env-dump "env-dump (second inline span on the line)" 'Use `ls` then `env | awk -F= x` here.'
case_fail env-dump "env-dump (bare env in an inline span)" 'Then run `env` and read it.'
case_fail env-dump "env-dump (export -p piped to sed)" 'export -p | sed s/x/y/'
case_fail env-dump "env-dump (declare -p piped to a line-printing grep)" 'declare -p | grep TOKEN'
case_fail env-dump "env-dump (set piped to tee; grep -q later, not directly after)" 'set | tee /dev/stderr | grep -q X'
case_pass "env-dump: presence-only grep directly after export -p" 'export -p | grep -q FOO'
case_pass "env-dump: presence-only grep in an inline span" 'Check with `env | grep -q FOO` first.'
case_pass "env-dump: prose between two spans is not a span" 'Use `A` set `B` here.'
case_pass "env-dump: unpaired backtick run is literal" 'A ``` env | cut ` x'
# The env-grep exemption is per pipe stage: only the grep directly after env counts (2f4ml.30).
case_fail env-grep "env-grep (later grep -q after tee does not exempt)" 'env | grep TOKEN | tee /dev/stderr | grep -q X'
case_fail env-grep "env-grep (grep -q after & does not exempt)" 'env | grep TOKEN & grep -q X f'
case_fail env-grep "env-grep (grep -q in a trailing comment does not exempt)" 'env | grep TOKEN  # not grep -q'
case_fail env-grep "env-grep (pgrep -c does not exempt)" 'env | grep TOKEN | pgrep -c x'
case_pass "env-grep: -qE directly after env" "env | grep -qE '^X'"
case_pass "env-grep: -c directly after env" "env | grep -c '^X='"
# A dump command is judged at EVERY command boundary, each command on its own (2f4ml.30 review).
case_fail env-dump "env-dump (after cd /;)" 'cd /; env | cut -d= -f1'
case_fail env-dump "env-dump (after an assignment;)" 'x=1; env | cut -d= -f1'
case_fail env-dump "env-dump (after then)" 'if true; then env | cut -d= -f1; fi'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail env-dump "env-dump (after cd and &&)" 'cd "$repo" && env | sort'
case_fail env-dump "env-dump (a presence-only first command exempts no later one)" 'env | grep -q X; env | cut -d= -f1'
case_fail env-dump "env-dump (bare env after a presence-only command)" 'env | grep -q X; env'
case_fail env-dump "env-dump (after && inside an inline span)" 'Run `cd x && env | cut -d= -f1` here.'
# Dump forms: bare export/declare/typeset, option-only declare/typeset, env with options,
# redirections, a path, a wrapper or a subshell/group.
case_fail env-dump "env-dump (bare export)" 'export'
case_fail env-dump "env-dump (export -p redirected)" 'export -p > out.txt'
case_fail env-dump "env-dump (bare declare)" 'declare'
case_fail env-dump "env-dump (declare -x)" 'declare -x'
case_fail env-dump "env-dump (declare -p)" 'declare -p'
case_fail env-dump "env-dump (declare -px piped to cut)" 'declare -px | cut -c1-40'
case_fail env-dump "env-dump (declare -xp)" 'declare -xp'
case_fail env-dump "env-dump (typeset -p)" 'typeset -p'
case_fail env-dump "env-dump (typeset -x piped to cut)" 'typeset -x | cut -c1-40'
case_fail env-dump "env-dump (bare typeset)" 'typeset'
case_fail env-dump "env-dump (env -0 piped to tr)" "env -0 | tr '\\0' '\\n'"
case_fail env-dump "env-dump (env -u FOO piped to cut)" 'env -u FOO | cut -d= -f1'
case_fail env-dump "env-dump (env 2>&1 piped to cut)" 'env 2>&1 | cut -d= -f1'
case_fail env-dump "env-dump (env redirected to stderr)" 'env >&2'
case_fail env-dump "env-dump (/usr/bin/env piped to cut)" '/usr/bin/env | cut -d= -f1'
case_fail env-dump "env-dump (command env piped to cut)" 'command env | cut -d= -f1'
case_fail env-dump "env-dump (sudo env piped to cut)" 'sudo env | cut -d= -f1'
case_fail env-dump "env-dump (subshell env piped to cut)" '( env ) | cut -d= -f1'
case_fail env-dump "env-dump (group env piped to cut)" '{ env; } | cut -d= -f1'
case_fail env-dump "env-dump (bare env with a trailing comment)" 'env  # list everything'
case_fail env-dump "env-dump (bare-word span flagged by design)" 'The `set` builtin lists every variable.'
case_pass "env-dump: export FOO=bar" 'export FOO=bar'
case_pass "env-dump: export FOO" 'export FOO'
case_pass "env-dump: declare -p NAME (one named variable)" 'declare -p NAME'
case_pass "env-dump: declare -a x" 'declare -a x'
case_pass "env-dump: env -i bash runs a command" 'env -i bash -c true'
case_pass "env-dump: env FOO=1 cmd runs a command" 'env FOO=1 cmd'
case_pass "env-dump: env -i alone prints an empty environment" 'env -i'
case_pass "env-dump: env -i in an inline span" 'Run `env -i` to drop them all.'
case_pass "env-dump: env - FOO=1 prints only what it sets" 'env - FOO=1 | cut -d= -f1'
case_pass "env-dump: set -euo pipefail" 'set -euo pipefail'
case_pass "env-dump: set -e" 'set -e'
case_pass "env-dump: set -o pipefail" 'set -o pipefail'
case_pass "env-dump: typeset -i n=0" 'typeset -i n=0'
case_pass "env-dump: set then presence-only grep" 'set | grep -q FOO'
case_pass "env-dump: presence-only grep after cd and &&" 'cd x && env | grep -c FOO'
# Second review (2f4ml.30): lookups, glued option values, env -i with expanded values, prefixed
# lines, value-taking wrapper options, function listings, parenthesised prose.
case_pass "env-dump: command -v env is a lookup" 'command -v env'
case_pass "env-dump: command -v env with a fallback" 'command -v env >/dev/null || echo missing'
case_pass "env-dump: command -V set is a lookup" 'command -V set'
case_fail env-dump "env-dump (env -ui: -u with glued value i)" 'env -ui | cut -d= -f1'
case_fail env-dump "env-dump (env -ulibdir: -u with glued value)" 'env -ulibdir | cut -d= -f1'
case_fail env-dump "env-dump (env -Cdist: -C with glued value)" 'env -Cdist | cut -d= -f1'
case_fail env-dump "env-dump (env -P takes a value)" 'env -P /usr/bin | cut -d= -f1'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail env-dump "env-dump (env -i with an expanded secret)" 'env -i GH_TOKEN="$GH_TOKEN"'
# shellcheck disable=SC2016  # literal fixture text, never expanded
case_fail env-dump "env-dump (env -i with an expanded secret piped to cut)" 'env -i "GH_TOKEN=$GH_TOKEN" | cut -d= -f2'
case_pass "env-dump: env -i FOO=1 piped to cut" 'env -i FOO=1 | cut -d= -f1'
case_pass "env-dump: env -i PATH=/usr/bin make runs a command" 'env -i PATH=/usr/bin make'
case_fail env-dump "env-dump (shell prompt prefix)" '$ env | cut -d= -f1'
case_fail env-dump "env-dump (bare env after a prompt)" '$ env'
case_fail env-dump "env-dump (list item prefix)" '- env | sort'
case_fail env-dump "env-dump (numbered list prefix)" '1. env | sort'
case_fail env-dump "env-dump (YAML key prefix)" 'run: env | sort'
case_fail env-dump "env-dump (YAML list and key prefix)" '  - run: env | sort'
case_fail env-dump "env-dump (JSON command string)" '"command": "env | sort"'
case_fail env-dump "env-dump (escaped pipe in a table-cell span)" '| `env \| sort` | lists vars |'
case_pass "env-dump: key prefix then set with arguments" 'Note: set the flag before you start.'
case_pass "env-dump: parenthesised word in prose" 'Variables live in the environment (env) of the process.'
case_fail env-dump "env-dump (time -p wrapper)" 'time -p env | cut -d= -f1'
case_fail env-dump "env-dump (stdbuf -oL wrapper)" 'stdbuf -oL env | cut -d= -f1'
case_fail env-dump "env-dump (stdbuf -o L wrapper)" 'stdbuf -o L env | cut -d= -f1'
case_fail env-dump "env-dump (sudo -u NAME wrapper)" 'sudo -u me env | cut -d= -f1'
case_fail env-dump "env-dump (nice -n 5 wrapper)" 'nice -n 5 env | cut -d= -f1'
case_fail env-dump "env-dump (command substitution)" 'x=$(env)'
case_fail env-dump "env-dump (case arm)" 'case x in x) env | cut -d= -f1 ;; esac'
case_fail env-dump "env-dump (subshell set)" '( set -o posix; set ) | cut -c1-80'
case_pass "env-dump: declare -F lists function names only" 'declare -F'
case_pass "env-dump: typeset -F lists function names only" 'typeset -F'
# Function bodies can embed literal keys (rc-file functions in a shell snapshot): -f is a dump (final review).
case_fail env-dump "env-dump (declare -f prints function bodies)" 'declare -f'
case_fail env-dump "env-dump (typeset -f prints function bodies)" 'typeset -f'
case_fail env-dump "env-dump (declare -pf prints function bodies)" 'declare -pf'
case_fail env-dump "env-dump (declare -fp prints function bodies)" 'declare -fp'
# A ( glued to a reserved word opens a subshell (final review: regression in e52c1cd).
case_fail env-dump "env-dump (if glued to a subshell)" 'if(env|cut -d= -f1);then :;fi'
case_fail env-dump "env-dump (while glued to a subshell)" 'while(env|cut -d= -f1);do break;done'
case_fail env-dump "env-dump (then glued to a subshell)" 'if true;then(env|cut -d= -f1);fi'
case_fail env-dump "env-dump (! glued to a subshell)" '!(env)|cut -d= -f1'
case_fail env-dump "env-dump (do glued to a subshell)" 'for i in 1;do(env|cut -d= -f1);done'
case_fail env-dump "env-dump (else glued to a subshell)" 'if false;then :;else(env|cut -d= -f1);fi'
case_fail env-dump "env-dump ({ glued to a subshell)" '{(env)}|cut -d= -f1'
# Redirections with no space before them (final review).
case_fail env-dump "env-dump (env>/dev/stdout)" 'env>/dev/stdout'
case_fail env-dump "env-dump (env>&2)" 'env>&2'
case_fail env-dump "env-dump (set>/dev/stderr)" 'set>/dev/stderr'
case_fail env-dump "env-dump (export -p>out)" 'export -p>out'
run_cases

# A NUL byte makes GNU grep read the file as binary ("binary file matches") and print no lines;
# the scan must read it as text (final review). Only GNU grep goes red here.
stage; printf 'x\000y\nprintenv HOME\n' >> "$FIX/skills/x/SKILL.md"
expect_fail "file with a NUL byte is still scanned" "$(rule printenv)"

# Fail closed: an awk error must FAIL the guard, never silently drop lines (2f4ml.30 review).
# A PATH shim awk exits 2 when its arguments contain SHIM_MATCH (empty: every call), else runs the real awk.
SHIM="$(mktemp -d)"
trap 'rm -rf "$FIX" "$SHIM"' EXIT
printf '#!/bin/sh\ncase "$*" in *"$SHIM_MATCH"*) exit 2 ;; esac\nexec %s "$@"\n' "$(command -v awk)" > "$SHIM/awk"
chmod +x "$SHIM/awk"
stage
expect_pass "awk shim matching nothing" env PATH="$SHIM:$PATH" SHIM_MATCH=no-such-arg "$BASH" "$GUARD" "$FIX"
expect_fail "awk error: every awk call" '^FAIL: awk' env PATH="$SHIM:$PATH" SHIM_MATCH= "$BASH" "$GUARD" "$FIX"
expect_fail "awk error: inline-span stream" '^FAIL: awk' env PATH="$SHIM:$PATH" SHIM_MATCH='RLENGTH == n' "$BASH" "$GUARD" "$FIX"
expect_fail "awk error: env-dump scan" '^FAIL: awk' env PATH="$SHIM:$PATH" SHIM_MATCH='GQRE' "$BASH" "$GUARD" "$FIX"
expect_fail "awk error: env-grep strip" '^FAIL: awk' env PATH="$SHIM:$PATH" SHIM_MATCH='ENVIRON["RE"]' "$BASH" "$GUARD" "$FIX"
# Same for grep: an error (rc 2) must FAIL the guard, not read as "no match" (2f4ml.30 review).
GSHIM="$(mktemp -d)"
trap 'rm -rf "$FIX" "$SHIM" "$GSHIM"' EXIT
printf '#!/bin/sh\ncase "$*" in *"$SHIM_MATCH"*) exit 2 ;; esac\nexec %s "$@"\n' "$(command -v grep)" > "$GSHIM/grep"
chmod +x "$GSHIM/grep"
stage
expect_pass "grep shim matching nothing" env PATH="$GSHIM:$PATH" SHIM_MATCH=no-such-arg "$BASH" "$GUARD" "$FIX"
expect_fail "grep error: every grep call" '^FAIL: grep' env PATH="$GSHIM:$PATH" SHIM_MATCH= "$BASH" "$GUARD" "$FIX"
expect_fail "grep error: env-grep scan" '^FAIL: grep' env PATH="$GSHIM:$PATH" SHIM_MATCH='-nHE -- (env|printenv)' "$BASH" "$GUARD" "$FIX"
expect_fail "grep error: env-grep strip check" '^FAIL: grep' env PATH="$GSHIM:$PATH" SHIM_MATCH='-Eq -- (env|printenv)' "$BASH" "$GUARD" "$FIX"
expect_fail "grep error: printenv scan" '^FAIL: grep' env PATH="$GSHIM:$PATH" SHIM_MATCH='printenv([^' "$BASH" "$GUARD" "$FIX"
expect_fail "grep error: value-fallback scan" '^FAIL: grep' env PATH="$GSHIM:$PATH" SHIM_MATCH=':?-[^}]' "$BASH" "$GUARD" "$FIX"
expect_fail "grep error: echo-secret scan" '^FAIL: grep' env PATH="$GSHIM:$PATH" SHIM_MATCH='(echo|printf)' "$BASH" "$GUARD" "$FIX"
expect_fail "grep error: gh-token scan" '^FAIL: grep' env PATH="$GSHIM:$PATH" SHIM_MATCH='auth' "$BASH" "$GUARD" "$FIX"
stage; mutate 'printenv' hooks/h;                   expect_fail "hooks/ is scanned" '^SECRET-ECHO: hooks/h:[0-9]+: printenv$'


# Regression net: reviewer probe sets as data (cases separated by a "----" line). Every case is
# independent (blank line between them); the guard runs once and each case's line range is
# checked for a hit (must-flag) or none (clean).
DATA="$ROOT/tests/skills/secret-echo-data"
check_cases() {  # label file want(flag|clean)
  local label="$1" file="$2" want="$3" bad
  stage
  awk -v out="$FIX/skills/x/SKILL.md" 'BEGIN{ printf "" > out }
    /^----$/ { print "" >> out; next } { print $0 >> out }' "$file"
  "$BASH" "$GUARD" "$FIX" 2>&1 | sed -n 's/^SECRET-ECHO: [^:]*:\([0-9]*\): .*/\1/p' | sort -un > "$FIX/hits"
  bad="$(awk -v want="$want" -v hits="$FIX/hits" '
    BEGIN { while ((getline h < hits) > 0) hit[h] = 1; ln = 1; new = 1 }
    function fin(   i, f) { f = 0; for (i = s; i < ln; i++) if (i in hit) f = 1
      if ((want == "flag") != f) print "  " (want == "flag" ? "NOT flagged: " : "flagged: ") txt
      new = 1; txt = "" }
    /^----$/ { fin(); ln++; next }
    { if (new) { s = ln; new = 0; txt = $0 } else txt = txt " / " $0; ln++ }
    END { if (!new) fin() }' "$file")"
  if [ -n "$bad" ]; then
    echo "SELFTEST FAIL: $label"; printf '%s\n' "$bad"; fails=1
  else
    echo "OK   $label"
  fi
}
check_cases "probe set: must-flag cases all flagged" "$DATA/must-flag.txt" flag
check_cases "probe set: clean/exempt-prose cases stay clean" "$DATA/clean.txt" clean

# Empty tree: zero files scanned must never be a PASS.
rm -rf "$FIX"; FIX="$(mktemp -d)"
expect_fail "empty tree" '^FAIL: no files scanned under '

# Production path: a git repo, guard run with no ROOT from inside skills/.
# The guard must anchor to its own repo root and scan tracked files.
# shellcheck disable=SC2317,SC2329  # invoked indirectly, as a command word of expect_*
in_skills() { (cd "$G/skills" && "$BASH" ../scripts/check-secret-echo.sh); }
gitc() { git -C "$G" -c user.name=t -c user.email=t@example.invalid \
  -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }
stage; G="$FIX"
mkdir -p "$G/scripts"; cp -f "$GUARD" "$G/scripts/check-secret-echo.sh"
gitc init -q; gitc add skills scripts; gitc commit -qm init
expect_pass "git repo, no ROOT, run from skills/" in_skills
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'echo "$DB_PASS"'
expect_fail "git repo: tracked dirty file" "$(rule echo-secret)" in_skills
printf 'garbage' > "$G/.git/index"
expect_fail "git ls-files error" '^FAIL: git ls-files failed' in_skills

exit "$fails"
