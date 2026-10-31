#!/usr/bin/env bash
# Guard-the-guards for check-secret-echo.sh. Stage a synthetic fixture tree,
# confirm the guard PASSES the clean controls (including the presence-only
# idioms ${NAME:-} and grep -q, which must never be flagged), then apply one
# mutation per rule and confirm it FAILS each time, naming that rule's id.
# Also covers hooks/, an empty tree, the no-ROOT git ls-files path, and a
# failing git ls-files. Fixture text uses placeholder names only - no
# real-token-shaped literals.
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
  [ $# -gt 0 ] || set -- bash "$GUARD" "$FIX"
  if "$@" >/dev/null 2>&1; then
    echo "OK   clean fixture passes: $label"
  else
    echo "SELFTEST FAIL: clean fixture should pass but failed: $label"; fails=1
  fi
}
expect_fail() {  # label output-regex [cmd...]   (default cmd: guard on $FIX)
  local label="$1" want="$2" out; shift 2
  [ $# -gt 0 ] || set -- bash "$GUARD" "$FIX"
  if out="$("$@" 2>&1)"; then
    echo "SELFTEST FAIL: mutation NOT caught: $label"; fails=1
  elif ! printf '%s\n' "$out" | grep -Eq -- "$want"; then
    echo "SELFTEST FAIL: caught, but output lacks /$want/: $label"; fails=1
  else
    echo "OK   mutation caught: $label"
  fi
}

stage
expect_pass "clean"

stage; mutate 'env | grep TOKEN';                   expect_fail "env-grep"        "$(rule env-grep)"
stage; mutate 'env | grep -q X; env | grep TOKEN';  expect_fail "env-grep (-q exempts its own segment only)" "$(rule env-grep)"
stage; mutate 'printenv';                           expect_fail "printenv"        "$(rule printenv)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'echo "${API_KEY:-none}"'
expect_fail "value-fallback (echo)" "$(rule value-fallback)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'curl -H "X-Api: ${API_KEY:-none}" https://example.invalid'
expect_fail "value-fallback (no echo)" "$(rule value-fallback)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'echo "$DB_PASS"'
expect_fail "echo-secret"     "$(rule echo-secret)"
stage; mutate 'gh auth token';                      expect_fail "gh-token (gh auth token)" "$(rule gh-token)"
stage; mutate 'gh auth status -t';                  expect_fail "gh-token (status -t)" "$(rule gh-token)"
stage; mutate 'gh auth status --show-token';        expect_fail "gh-token (status --show-token)" "$(rule gh-token)"
stage; mutate 'gh auth status --hostname github.com -t'; expect_fail "gh-token (status --hostname -t)" "$(rule gh-token)"
stage; mutate 'true && gh auth token';              expect_fail "gh-token (after &&)" "$(rule gh-token)"
stage; mutate 'gh auth status 2>&1 -t'; expect_fail "gh-token (gh auth status 2>&1 -t)" "$(rule gh-token)"
stage; mutate 'gh auth status 2>&1 --show-token'; expect_fail "gh-token (gh auth status 2>&1 --show-token)" "$(rule gh-token)"
stage; mutate 'gh auth status &>/dev/null -t'; expect_fail "gh-token (gh auth status &>/dev/null -t)" "$(rule gh-token)"
stage; mutate 'gh auth status -ta'; expect_fail "gh-token (gh auth status -ta)" "$(rule gh-token)"
stage; mutate 'gh auth git-credential get'; expect_fail "gh-token (gh auth git-credential get)" "$(rule gh-token)"
stage; mutate 'git credential fill'; expect_fail "gh-token (git credential fill)" "$(rule gh-token)"
stage; mutate 'gh config get oauth_token'; expect_fail "gh-token (gh config get oauth_token)" "$(rule gh-token)"
stage; mutate 'gh config get -h github.com oauth_token'; expect_fail "gh-token (gh config get -h github.com oauth_token)" "$(rule gh-token)"
stage; mutate 'gh config get oauth_token --host github.com'; expect_fail "gh-token (gh config get oauth_token --host github.com)" "$(rule gh-token)"
stage; mutate 'cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'cat "$XDG_CONFIG_HOME/gh/hosts.yml"'
expect_fail "gh-token (cat XDG hosts.yml)" "$(rule gh-token)"
stage; mutate 'gh -R x auth token'; expect_fail "gh-token (gh -R x auth token)" "$(rule gh-token)"
stage; mutate 'gh auth --hostname x token'; expect_fail "gh-token (gh auth --hostname x token)" "$(rule gh-token)"
stage; mutate $'gh auth status --hostname github.com \\\n  --show-token'; expect_fail "gh-token (split across 2 lines)" "$(rule gh-token)"
stage; mutate $'gh auth status \\\n  --hostname github.com \\\n  -t'; expect_fail "gh-token (split across 3 lines)" "$(rule gh-token)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate $'echo \\\n  "$DB_PASS"'
expect_fail "echo-secret (split across lines)" "$(rule echo-secret)"
stage; mutate $'env \\\n  | grep TOKEN'; expect_fail "env-grep (split across lines)" "$(rule env-grep)"
stage; mutate $'gh auth status \\\n  >/dev/null'; expect_pass "continuation of a clean command stays clean"
stage; mutate $'printen\\\nv'; expect_fail "printenv mid-word split" "$(rule printenv)"
stage; mutate $'gh auth tok\\\nen'; expect_fail "gh-token (tok\ en split)" "$(rule gh-token)"
stage; mutate $'gh au\\\nth token'; expect_fail "gh-token (gh au\ th split)" "$(rule gh-token)"
stage; mutate $'gh auth status -\\\nt'; expect_fail "gh-token (-\ t split)" "$(rule gh-token)"
stage; mutate $'gh auth status --show-\\\ntoken'; expect_fail "gh-token (--show-\ token split)" "$(rule gh-token)"
stage; mutate 'git -C . credential fill'; expect_fail "gh-token (git -C credential)" "$(rule gh-token)"
stage; mutate 'git -c credential.helper= credential fill'; expect_fail "gh-token (git -c credential)" "$(rule gh-token)"
stage; mutate 'git credential-manager-core get'; expect_fail "gh-token (credential-manager-core)" "$(rule gh-token)"
stage; mutate 'git-credential-osxkeychain get'; expect_fail "gh-token (git-credential-osxkeychain)" "$(rule gh-token)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'cat "$GH_CONFIG_DIR/hosts.yml"'; expect_fail "gh-token (GH_CONFIG_DIR hosts.yml)" "$(rule gh-token)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate 'cat ${GH_CONFIG_DIR}/hosts.yml'; expect_fail "gh-token (braced GH_CONFIG_DIR)" "$(rule gh-token)"
stage; mutate 'rg oauth_token ~/.config/gh/hosts.yml'; expect_fail "gh-token (rg hosts.yml)" "$(rule gh-token)"
stage; mutate 'head ~/.config/gh/hosts.yml'; expect_fail "gh-token (head hosts.yml)" "$(rule gh-token)"
stage; mutate '$ cat ~/.config/gh/hosts.yml'; expect_fail "gh-token ($ prompt cat hosts.yml)" "$(rule gh-token)"
stage; mutate 'true; cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (after ; cat hosts.yml)" "$(rule gh-token)"
stage; mutate 'gh auth status "-t"'; expect_fail "gh-token (quoted -t)" "$(rule gh-token)"
stage; mutate 'gh auth status '\''--show-token'\'''; expect_fail "gh-token (quoted --show-token)" "$(rule gh-token)"
stage; mutate 'gh auth "token"'; expect_fail "gh-token (quoted token)" "$(rule gh-token)"
stage; mutate 'gh "auth" token'; expect_fail "gh-token (quoted auth)" "$(rule gh-token)"
stage; mutate 'gh auth status 2>&1 "-t"'; expect_fail "gh-token (2>&1 quoted -t)" "$(rule gh-token)"
stage; mutate 'gh config get "oauth_token"'; expect_fail "gh-token (quoted oauth_token)" "$(rule gh-token)"
stage; mutate 'gh auth status >| out -t'; expect_fail "gh-token (>| redirect)" "$(rule gh-token)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate $'echo "${GH_TO\\\nKEN}"'; expect_fail "echo-secret (mid-word split)" "$(rule echo-secret)"
stage
# shellcheck disable=SC2016  # literal fixture text, never expanded
mutate $'echo "$GH_\\\nTOKEN"'; expect_fail "echo-secret (mid-name split)" "$(rule echo-secret)"
stage; mutate 'sudo cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (sudo cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'command cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (command cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'exec cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (exec cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'time cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (time cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'x; sudo -u me cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (x; sudo -u me cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'bash -c '\''cat ~/.config/gh/hosts.yml'\'''; expect_fail "gh-token (bash -c cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'sh -c "cat ~/.config/gh/hosts.yml"'; expect_fail "gh-token (sh -c cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'ssh host '\''cat ~/.config/gh/hosts.yml'\'''; expect_fail "gh-token (ssh host cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'su -c '\''cat ~/.config/gh/hosts.yml'\'''; expect_fail "gh-token (su -c cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '1. cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (1. cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '- cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (- cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '> cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (> cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '/bin/cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (/bin/cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '\cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'x=1 cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (x=1 cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'env cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (env cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'nice cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (nice cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'timeout 5 cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (timeout 5 cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'stdbuf -o0 cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (stdbuf -o0 cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'doas cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (doas cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'watch cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (watch cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'docker exec box cat /root/.config/gh/hosts.yml'; expect_fail "gh-token (docker exec box cat /root/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '{ cat ~/.config/gh/hosts.yml; }'; expect_fail "gh-token ({ cat ~/.config/gh/hosts.yml; })" "$(rule gh-token)"
stage; mutate '! cat ~/.config/gh/hosts.yml'; expect_fail "gh-token (! cat ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'if cat ~/.config/gh/hosts.yml; then :; fi'; expect_fail "gh-token (if cat ~/.config/gh/hosts.yml; then :; fi)" "$(rule gh-token)"
stage; mutate 'until cat ~/.config/gh/hosts.yml; do :; done'; expect_fail "gh-token (until cat ~/.config/gh/hosts.yml; do :; done)" "$(rule gh-token)"
stage; mutate 'sudo head ~/.config/gh/hosts.yml'; expect_fail "gh-token (sudo head ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '/bin/head ~/.config/gh/hosts.yml'; expect_fail "gh-token (/bin/head ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '\head ~/.config/gh/hosts.yml'; expect_fail "gh-token (head ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'x=1 head ~/.config/gh/hosts.yml'; expect_fail "gh-token (x=1 head ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'bash -c '\''head ~/.config/gh/hosts.yml'\'''; expect_fail "gh-token (bash -c head ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '1. less ~/.config/gh/hosts.yml'; expect_fail "gh-token (1. less ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate '- tail -n 3 ~/.config/gh/hosts.yml'; expect_fail "gh-token (- tail -n 3 ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'ssh host '\''more ~/.config/gh/hosts.yml'\'''; expect_fail "gh-token (ssh host more ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'grep -r oauth_token ~/.config/gh'; expect_fail "gh-token (grep -r oauth_token ~/.config/gh)" "$(rule gh-token)"
stage; mutate 'rg oauth_token ~/.config/gh'; expect_fail "gh-token (rg oauth_token ~/.config/gh)" "$(rule gh-token)"
stage; mutate 'rg oauth_token "$GH_CONFIG_DIR"'; expect_fail "gh-token (rg oauth_token GH_CONFIG_DIR dir)" "$(rule gh-token)"
stage; mutate 'find ~/.config/gh -name hosts.yml -exec cat {} +'; expect_fail "gh-token (find ~/.config/gh -name hosts.yml -exec cat {} +)" "$(rule gh-token)"
stage; mutate 'find ~/.config/gh -type f -exec cat {} +'; expect_fail "gh-token (find ~/.config/gh -type f -exec cat {} +)" "$(rule gh-token)"
stage; mutate 'cat ~/.config/gh//hosts.yml'; expect_fail "gh-token (cat ~/.config/gh//hosts.yml)" "$(rule gh-token)"
stage; mutate 'cat ~/.config/gh/./hosts.yml'; expect_fail "gh-token (cat ~/.config/gh/./hosts.yml)" "$(rule gh-token)"
stage; mutate 'dd if=~/.config/gh/hosts.yml'; expect_fail "gh-token (dd if=~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'diff ~/.config/gh/hosts.yml /dev/null'; expect_fail "gh-token (diff ~/.config/gh/hosts.yml /dev/null)" "$(rule gh-token)"
stage; mutate 'paste ~/.config/gh/hosts.yml'; expect_fail "gh-token (paste ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'pr ~/.config/gh/hosts.yml'; expect_fail "gh-token (pr ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'fold ~/.config/gh/hosts.yml'; expect_fail "gh-token (fold ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'column -t ~/.config/gh/hosts.yml'; expect_fail "gh-token (column -t ~/.config/gh/hosts.yml)" "$(rule gh-token)"
stage; mutate 'See more about gh/hosts.yml in the gh docs.'; expect_pass "prose: more ... hosts.yml"
stage; mutate 'At the head of ~/.config/gh/hosts.yml is the host key.'; expect_pass "prose: head of hosts.yml"
stage; mutate 'The tail of ~/.config/gh is where credentials live.'; expect_pass "prose: tail of the gh config dir"
stage; mutate 'ls ~/.config/gh'; expect_pass "ls of the gh config dir is not a read"
stage; mutate 'find ~/.config/gh -type f | xargs cat'; expect_fail "gh-token (find ~/.config/gh -type f | xargs cat)" "$(rule gh-token)"
stage; mutate 'find ~/.config/gh -type f -execdir cat {} +'; expect_fail "gh-token (find ~/.config/gh -type f -execdir cat () +)" "$(rule gh-token)"
stage; mutate 'find ~/.config/gh -exec /bin/cat {} +'; expect_fail "gh-token (find ~/.config/gh -exec /bin/cat () +)" "$(rule gh-token)"
stage; mutate 'find ~/.config/gh -ok cat {} ;'; expect_fail "gh-token (find ~/.config/gh -ok cat ())" "$(rule gh-token)"
stage; mutate 'find ~/.config/gh -exec less {} +'; expect_fail "gh-token (find ~/.config/gh -exec less () +)" "$(rule gh-token)"
stage; mutate 'find ~/.config -name hosts.yml -exec cat {} +'; expect_fail "gh-token (find ~/.config -name hosts.yml -exec cat () +)" "$(rule gh-token)"
stage; mutate 'cat ~/.config/gh/*.yml'; expect_fail "gh-token (cat ~/.config/gh/*.yml)" "$(rule gh-token)"
stage; mutate 'cat ~/.config/gh/{hosts,config}.yml'; expect_fail "gh-token (cat ~/.config/gh/(hosts,config).yml)" "$(rule gh-token)"
stage; mutate 'find ~/.config/gh -type f | xargs head'; expect_fail "gh-token (find ~/.config/gh -type f | xargs head)" "$(rule gh-token)"
stage; mutate 'env | sort';                         expect_fail "env-dump"        "$(rule env-dump)"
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
  bash "$GUARD" "$FIX" 2>&1 | sed -n 's/^SECRET-ECHO: [^:]*:\([0-9]*\): .*/\1/p' | sort -un > "$FIX/hits"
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
in_skills() { (cd "$G/skills" && bash ../scripts/check-secret-echo.sh); }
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
