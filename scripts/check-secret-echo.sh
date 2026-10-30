#!/usr/bin/env bash
# Guard: skills/ and hooks/ must never contain examples that print a secret's
# value. Presence-only idioms (${NAME:-}, grep -q) are allowed.
# Usage: check-secret-echo.sh [ROOT]   (default ROOT: this script's repo root)
# A ROOT inside a git work tree scans `git ls-files skills hooks`; otherwise
# (e.g. the selftest fixture) it scans skills/ and hooks/ by find.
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

# Emit each file with backslash-continued lines (odd trailing backslashes) joined into
# their first physical line; the swallowed lines become empty so grep -n keeps the
# first physical line's number. An even run (two backslashes) is an escaped backslash: no join.
joined() { awk '{ buf=$0; pad=0
  while (match(buf, /\\+$/) && RLENGTH % 2 == 1) { sub(/\\$/, "", buf); if ((getline nxt) > 0) { buf = buf " " nxt; pad++ } else break }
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
GHOPT='([[:space:]]+-[^[:space:]]*([[:space:]]+[^-[:space:]][^[:space:]]*)?)*'  # gh/subcommand flags, each with an optional value
# `>&`/`&>` (2>&1, &>file) are redirects, not command boundaries; && || | |& ; still end the segment.
scan gh-token "(^|[^[:alnum:]_-])gh${GHOPT}[[:space:]]+auth${GHOPT}[[:space:]]+(token|status([^;|&]|[<>]&|&>)*[[:space:]](-[^-h=[:space:]t]*t[[:alpha:]]*|--show-token))([^[:alnum:]_-]|\$)"
scan gh-token '(^|[^[:alnum:]_-])gh[[:space:]]+auth[[:space:]]+git-credential[[:space:]]+get([^[:alnum:]_-]|$)'
scan gh-token '(^|[^[:alnum:]_-])git[[:space:]]+credential(-[[:alnum:]]+)?[[:space:]]+(fill|get)([^[:alnum:]_-]|$)'
scan gh-token '(^|[^[:alnum:]_-])gh[[:space:]]+config[[:space:]]+get([[:space:]]+[^;|&[:space:]]+)*[[:space:]]+oauth_token([^[:alnum:]_-]|$)'
scan gh-token '(^|[^[:alnum:]_-])(cat|less|more|head|tail|bat|grep|egrep|sed|awk|yq|jq|strings|xxd|base64|cp|tee)[[:space:]]+[^;|&]*gh/hosts\.yml'
scan gh-token '<[[:space:]]*[^[:space:]]*gh/hosts\.yml'

if [ "$fail" -ne 0 ]; then echo "FAIL"; exit 1; fi
echo "PASS: no secret-printing patterns in skills/ hooks/"
