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
See more about gh/hosts.yml in the gh docs.
At the head of ~/.config/gh/hosts.yml is the host key.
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
stage; mutate 'env | sort';                         expect_fail "env-dump"        "$(rule env-dump)"
stage; mutate 'printenv' hooks/h;                   expect_fail "hooks/ is scanned" '^SECRET-ECHO: hooks/h:[0-9]+: printenv$'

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
