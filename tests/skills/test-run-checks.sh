#!/usr/bin/env bash
# tests/skills/test-run-checks.sh: the runner of the checks stops a frozen one, names it, and runs several at once.
# Run: bash tests/skills/test-run-checks.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
T=$(mktemp -d) || exit 1; trap 'rm -rf "$T"' EXIT
export T
fail=0
# row <name> <exit code> <text that the output holds> <options> <lines...>
row() {
  local name=$1 want=$2 text=$3 opts=$4 out rc; shift 4
  # shellcheck disable=SC2086  # the options are words
  out=$(printf '%s\n' "$@" | python3 -I "$ROOT/scripts/run-checks.py" $opts 2>&1); rc=$?
  if [ "$rc" = "$want" ] && [[ $out == *"$text"* ]]; then echo "   ok:   $name"; else echo "   FAIL: $name: exit $rc, want $want and '$text' in: $out"; fail=1; fi
}
row "all pass" 0 "2 of 2 checks pass" "" "one|true" "two|echo hello"
row "the output of a check is shown" 0 "hello" "" "two|echo hello"
row "one fails, and it is named at the end" 1 "FAIL: two" "" "one|true" "two|exit 3"
row "a frozen check is stopped and named" 1 "FAIL: ice (stopped after 1 seconds)" "--limit 1" "ice|sleep 300" "one|true"
# The one that froze on 2027-01-02 was a child of a child, and it held the output open.
# shellcheck disable=SC2016  # the check expands these, not this script
row "its children stop too" 1 "stopped after 1 seconds" "--limit 1" 'ice|(trap "" TERM; sleep 301) & echo $! > "$T/child"; wait'
sleep 0.2
if kill -0 "$(cat "$T/child")" 2>/dev/null; then echo "   FAIL: a child of the frozen check still runs"; kill -9 "$(cat "$T/child")"; fail=1; else echo "   ok:   no child of the frozen check is left"; fi
# shellcheck disable=SC2016
row "a check that leaves a child behind does not hold the others" 0 "1 of 1 checks pass" "--limit 20" 'leaves|sleep 302 & echo $! > "$T/left"'
kill "$(cat "$T/left")" 2>/dev/null && { echo "   FAIL: a child that was left behind still runs"; fail=1; }
# Each waits for the file of the other, so they pass only side by side.
# shellcheck disable=SC2016
row "several run at once" 0 "2 of 2 checks pass" "--limit 20 --jobs 2" \
  'a|touch "$T/a"; until [ -e "$T/b" ]; do sleep 0.05; done' 'b|touch "$T/b"; until [ -e "$T/a" ]; do sleep 0.05; done'
# shellcheck disable=SC2016
row "a check with a time of its own runs before the others" 0 "2 of 2 checks pass" "--jobs 2 --alone slow" \
  'other|touch "$T/other"' 'slow|sleep 0.3; [ ! -e "$T/other" ]'
row "a long wait says what it waits for" 0 "still running: nap" "--say-every 1" "nap|sleep 2.5"
row "two checks with one name both count" 1 "1 of 2 checks pass" "" "same|false" "same|true"
# Stop the runner, as Ctrl-C or a closed window does: its checks are in groups of their own, so it has to stop them.
# More checks than jobs: one that waited for its turn must not start now.
for sign in INT HUP; do
  rm -f "$T"/nap-*
  for n in 1 2 3 4 5 6 7 8; do printf 'nap%s|echo $$ > "$T/nap-%s"; sleep 303\n' "$n" "$n"; done >"$T/naps"
  # Under nohup this test starts with HUP ignored, and the runner keeps that. So give it the usual one back.
  python3 -I -c 'import os, signal, sys; signal.signal(signal.SIGHUP, signal.SIG_DFL); os.execvp("python3", ["python3", "-I", *sys.argv[1:]])' \
    "$ROOT/scripts/run-checks.py" --jobs 2 <"$T/naps" >/dev/null 2>&1 & runner=$!
  for _ in $(seq 1 100); do [ -s "$T/nap-2" ] && break; sleep 0.05; done
  # A shell starts a background job with INT ignored. Python then keeps it ignored, unless the runner asks for it.
  kill -"$sign" "$runner"; wait "$runner" 2>/dev/null; sleep 0.5; left=0
  for f in "$T"/nap-*; do if kill -0 "$(cat "$f")" 2>/dev/null; then kill "$(cat "$f")"; left=$((left+1)); fi; done
  if [ "$left" = 0 ]; then echo "   ok:   a runner stopped by $sign leaves no check behind"; else echo "   FAIL: stopped by $sign, and $left checks go on"; fail=1; fi
done
# nohup asks for a run that outlives its window.
# shellcheck disable=SC2016
printf '%s\n' 'nap|echo $$ > "$T/hup"; sleep 1.5' >"$T/naps"
nohup python3 -I "$ROOT/scripts/run-checks.py" <"$T/naps" >"$T/out" 2>&1 & runner=$!
for _ in $(seq 1 100); do [ -s "$T/hup" ] && break; sleep 0.05; done
kill -HUP "$runner"; wait "$runner"; rc=$?
if [ "$rc" = 0 ] && grep -q '1 of 1 checks pass' "$T/out"; then echo "   ok:   nohup still protects a run"; else echo "   FAIL: nohup: exit $rc"; fail=1; fi
row "a name for --alone that no check has" 1 "no check has the name gone" "--alone gone" "one|true"
# shellcheck disable=SC2016
row "two checks that measure time run one by one" 0 "3 of 3 checks pass" "--jobs 3 --alone m1 --alone m2" \
  'other|touch "$T/o2"' 'm1|sleep 0.2; [ ! -e "$T/o2" ] && [ ! -e "$T/m2" ]' 'm2|touch "$T/m2"; [ ! -e "$T/o2" ]'
row "nothing to check is a failure" 1 "no checks" "" ""
if [ "$fail" = 0 ]; then echo "test-run-checks: PASS"; else echo "test-run-checks: FAIL"; fi
exit "$fail"
