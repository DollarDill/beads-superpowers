#!/usr/bin/env bash
# tests/hooks/test-no-heredoc.sh: the start hook feeds no text to itself through a pipe
#
# From bash 5.1, a here-document or here-string of up to 16 KB goes through a pipe that
# bash fills before anything reads it. When macOS is short of pipe memory a pipe holds
# only 512 bytes, so bash waits for ever and the session never starts.
# A process substitution (< <(cmd)) is safe: another process writes while bash reads.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
fail=0
for f in hooks/run-hook.cmd hooks/run-hook-unix.sh hooks/session-start hooks/session-start-memories; do
  [ -f "$f" ] || { echo "FAIL: $f is missing"; fail=1; continue; }
  # A comment starts a line or follows a space. A # inside ${x#y} is code
  if hits=$(sed -E 's/(^|[[:space:]])#.*//' "$f" | grep -nE '<<'); then
    echo "FAIL: $f feeds itself text:"; printf '%s\n' "$hits" | cut -c1-120; fail=1
  fi
done
[ "$fail" -eq 0 ] && echo "PASS: no here-document and no here-string in the start hook"
exit "$fail"
