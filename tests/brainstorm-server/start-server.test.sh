#!/usr/bin/env bash
# start-server.sh: a flag with no value stops at once, a relative project folder works,
# and Cursor keeps the server in the foreground. Needs node.
set -uo pipefail
SRC="$(cd "$(dirname "$0")/../.." && pwd)/skills/brainstorming/scripts/start-server.sh"
TMP=$(cd "$(mktemp -d)" && pwd -P)
fail=0
ok() { echo "   ok:   $1"; }
bad() { echo "   FAIL: $1"; fail=1; }
stop_servers() {
  local f
  for f in "$TMP"/*/.internal/brainstorm/*/state/server.pid; do
    [ -f "$f" ] && kill "$(cat "$f")" 2>/dev/null
  done
  return 0
}
trap 'stop_servers; sleep 0.3; rm -rf "$TMP"' EXIT
cd "$TMP" || exit 1

# Run the script for at most 12 seconds: OUT holds its output, RC its exit code, 124 when it had to be stopped
run() {
  "$@" > "$TMP/out" 2>&1 &
  local pid=$! n=0
  while kill -0 "$pid" 2>/dev/null; do
    n=$((n + 1))
    if [ "$n" -gt 120 ]; then
      kill -9 "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; OUT=$(cat "$TMP/out"); RC=124; return
    fi
    sleep 0.1
  done
  wait "$pid"; RC=$?; OUT=$(cat "$TMP/out")
}

for flag in --project-dir --host --url-host --idle-timeout-minutes; do
  run bash "$SRC" "$flag"
  if [ "$RC" -eq 1 ] && [ "$OUT" = "{\"error\": \"Missing value for $flag\"}" ]; then ok "$flag with no value"
  else bad "$flag with no value: exit $RC, $OUT"; fi
done
run bash "$SRC" --project-dir --open
if [ "$RC" -eq 1 ] && [ "$OUT" = '{"error": "Missing value for --project-dir"}' ]; then ok "a flag is not a value"
else bad "a flag is not a value: exit $RC, $OUT"; fi

if ! command -v node >/dev/null 2>&1; then
  echo "   SKIP: node not installed, so no server was started"
else
  mkdir -p proj
  run bash "$SRC" --project-dir ./proj --background
  case "$RC:$OUT" in 0:*server-started*) ok "a relative project folder starts" ;; *) bad "relative project folder: exit $RC, $OUT" ;; esac
  if compgen -G "$TMP/proj/.internal/brainstorm/*/state/server.pid" >/dev/null; then ok "its files are in that folder"
  else bad "no session files in ./proj"; fi

  # Cursor ends what a finished command left behind, so there the script must stay and hold the server
  mkdir -p cur
  CURSOR_AGENT=1 bash "$SRC" --project-dir "$TMP/cur" > "$TMP/cur.out" 2>&1 &
  held=$!; n=0
  until grep -q server-started "$TMP/cur.out" 2>/dev/null || [ "$n" -gt 80 ]; do n=$((n + 1)); sleep 0.1; done
  sleep 3
  if kill -0 "$held" 2>/dev/null; then ok "Cursor: the server stays in the foreground"
  else bad "Cursor: the script returned"; fi
  stop_servers; wait "$held" 2>/dev/null
fi

if [ "$fail" = 0 ]; then echo "start-server: PASS"; else echo "start-server: FAIL"; fi
exit "$fail"
