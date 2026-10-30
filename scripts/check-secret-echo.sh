#!/usr/bin/env bash
# Guard: skills/ and hooks/ must never contain examples that print a secret's
# value. Presence-only idioms (${NAME:-}, grep -q) are allowed.
# Usage: check-secret-echo.sh [ROOT]   (default ROOT: this script's repo root)
# A ROOT inside a git work tree scans `git ls-files skills hooks`; otherwise
# (e.g. the selftest fixture) it scans skills/ and hooks/ by find.
#
# Accepted limits of a static, line-based check (maintainer decision 2026-10-30). Still
# NOT caught: editors/pagers opening hosts.yml (vim, nano, open); relative reads such as
# `cd ~/.config/gh && cat hosts.yml` or globs (`~/.config/gh/*.yml`); commands assembled
# in variables or eval; continuation by a trailing `|` or `&&` (only backslash
# continuation is joined); a hosts.yml or gh-config-dir reader not in the reader list
# (python, node, perl, ...); and an `echo`/`printf` of a secret whose name matches no
# CLASS word. Heredoc bodies and fenced code lines ARE scanned like any other line.
# Prose: reader names that are ordinary English words (less more head tail sort cut paste
# fold column diff pr) flag only in command position, so "the head of ~/.config/gh/hosts.yml"
# is clean; every other reader name flags anywhere before the path, so prose that uses
# one of those as a word before a hosts.yml path (e.g. "the cat of gh/hosts.yml") flags.
set -uo pipefail

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT" || { echo "FAIL: cannot cd to $ROOT"; exit 1; }

if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  list="$(git ls-files skills hooks)" || { echo "FAIL: git ls-files failed under $ROOT"; exit 1; }
else
  list="$(find skills hooks -type f 2>/dev/null)"
fi
files=()
while IFS= read -r f; do [ -f "$f" ] && files+=("$f"); done <<< "$list"
[ "${#files[@]}" -gt 0 ] || { echo "FAIL: no files scanned under $ROOT"; exit 1; }

CLASS='[A-Z_]*(TOKEN|SECRET|KEY|PASS|CRED|IDENTITY)[A-Z_]*'
fail=0
hit() { echo "SECRET-ECHO: $1:$2: $3"; fail=1; }
segments() { awk '{ gsub(/;|&&|\|\|/, "\n"); print }'; }  # split on ; && ||

# Emit each file as the shell would read it: a physical line ending in an odd number of
# backslashes is joined to the next with NO inserted character (bash deletes backslash-newline,
# even mid-word); simple quotes are dropped so `gh auth "token"` matches like the bare form.
# Swallowed lines become empty so grep -n keeps the first physical line's number. An even
# run (two backslashes) is an escaped backslash: no join.
joined() { awk '{ buf=$0; pad=0
  while (match(buf, /\\+$/) && RLENGTH % 2 == 1) { sub(/\\$/, "", buf); if ((getline nxt) > 0) { buf = buf nxt; pad++ } else break }
  gsub(/["'"'"']/, "", buf)
  print buf; for (i = 0; i < pad; i++) print "" }' "$1"; }

scan() {  # rule-id regex [exclude-regex: exempts one ;/&&/|| segment, not the line]
  local f n line left
  for f in "${files[@]}"; do
    while IFS=: read -r n line; do
      [ -n "$n" ] || continue
      if [ -n "${3:-}" ]; then
        left="$(printf '%s\n' "$line" | segments | grep -E -- "$2" | grep -Ev -- "$3")"
        [ -n "$left" ] || continue
      fi
      hit "$f" "$n" "$1"
    done < <(joined "$f" | grep -nE -- "$2" 2>/dev/null)
  done
}

scan env-grep '(env|printenv)[[:space:]]*\|[[:space:]]*grep' 'grep[[:space:]]+-[A-Za-z]*q'
scan printenv '\bprintenv\b'
scan value-fallback "\\$\\{${CLASS}:?-[^}]"
scan echo-secret "(echo|printf)[^#]*\\$\\{?${CLASS}"
scan env-dump '^[[:space:]]*(env|export -p|declare -px?|set)[[:space:]]*(\|[[:space:]]*(sort|less|more|head|tail|cat)\b.*)?$'
GHOPT='([[:space:]]+-[^[:space:]]*([[:space:]]+[^-[:space:]][^[:space:]]*)?)*'  # gh/git flags, each with an optional value
# `>&` `&>` `>|` (2>&1, &>file, clobber) are redirects, not command boundaries; && || | |& ; still end the segment.
scan gh-token "(^|[^[:alnum:]_-])gh${GHOPT}[[:space:]]+auth${GHOPT}[[:space:]]+(token|status([^;|&]|[<>]&|&>|>\\|)*[[:space:]](-[^-h=[:space:]t]*t[[:alpha:]]*|--show-token))([^[:alnum:]_-]|\$)"
scan gh-token '(^|[^[:alnum:]_-])gh[[:space:]]+auth[[:space:]]+git-credential[[:space:]]+get([^[:alnum:]_-]|$)'
scan gh-token "(^|[^[:alnum:]_-])git${GHOPT}[[:space:]]+credential(-[[:alnum:]_-]+)?[[:space:]]+(fill|get)([^[:alnum:]_-]|\$)"
scan gh-token '(^|[^[:alnum:]_-])git-credential(-[[:alnum:]_-]+)?[[:space:]]+(fill|get)([^[:alnum:]_-]|$)'
scan gh-token '(^|[^[:alnum:]_-])gh[[:space:]]+config[[:space:]]+get([[:space:]]+[^;|&[:space:]]+)*[[:space:]]+oauth_token([^[:alnum:]_-]|$)'
# hosts.yml / gh-config-dir reads. HOSTS is a hosts.yml path (gh/hosts.yml, gh//hosts.yml,
# gh/./hosts.yml, $GH_CONFIG_DIR/hosts.yml); DIR is the config dir itself (recursive reads).
HOSTS='(gh|GH_CONFIG_DIR[}]?)/+(\./+)*hosts\.yml'
DIR='((\.config|XDG_CONFIG_HOME[}]?)/gh|GH_CONFIG_DIR[}]?)/*([^[:alnum:]_./-]|$)'
# UNAMB readers are matched anywhere before the path. AMB readers are ordinary English words,
# so they must sit in command position: line start (markdown -, *, >, 1. markers and a `$ `
# prompt allowed), after ; & | ( { ` !, after VAR=val, or after a wrapper keyword with any
# options (sudo env timeout ssh bash -c ...); a /path/ prefix or backslash on the name is allowed.
UNAMB='(cat|tac|nl|bat|batcat|grep|egrep|fgrep|rg|ag|ack|sed|awk|uniq|od|hexdump|yq|jq|strings|xxd|base64|cp|tee|dd)'
AMB='(less|more|head|tail|sort|cut|paste|fold|column|diff|pr)'
WRAP='(sudo|doas|env|nice|timeout|stdbuf|watch|exec|command|time|xargs|if|until|while|then|do|else|ssh|su|bash|sh|zsh|-c)'
CP='(^[[:space:]]*([-*+>]|[0-9]+[.)])?[[:space:]]*|[;&|({`!][[:space:]]*|(^|[[:space:]])[[:alnum:]_]+=[^[:space:]]*[[:space:]]+|(^|[[:space:]])'"${WRAP}"'([[:space:]]+[^[:space:];&|]+)*[[:space:]]+)(\$[[:space:]]+)?([^[:space:];&|]*/|\\)?'
for T in "$HOSTS" "$DIR"; do
  scan gh-token '(^|[^[:alnum:]_-])'"${UNAMB}"'[[:space:]]+[^;|&]*'"${T}"
  scan gh-token "${CP}${AMB}"'[[:space:]]+[^;|&]*'"${T}"
done
scan gh-token '(^|[^[:alnum:]_-])find[[:space:]]+[^;|&]*'"${DIR}"'[^;|&]*(hosts\.yml|-exec[[:space:]]+'"${UNAMB}"')'
scan gh-token "<[[:space:]]*[^[:space:]]*${HOSTS}"

if [ "$fail" -ne 0 ]; then echo "FAIL"; exit 1; fi
echo "PASS: no secret-printing patterns in skills/ hooks/"
