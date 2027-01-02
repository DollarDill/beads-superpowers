#!/usr/bin/env bash
# tests/hooks/test-schema-refusal-notice.sh
# bd 1.4.0 refuses a database still at schema v66 until the operator runs the
# one-way `bd migrate schema`. The hook must detect that refusal and inject a
# fixed consent notice (never bd's own stderr), instead of silently injecting
# nothing and letting the agent follow the refusal's BD_ALLOW_MIGRATE hint.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HOOK="$ROOT/hooks/session-start"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/nobd" "$TMP/run" "$TMP/home"
CANARY="CANARY-7f3a-not-for-context"

# Real bd v1.4.0 refusal texts (home paths generalised). Both start with the
# misleading "Smart gate" line; nothing is actually applied.
{ cat <<'JSON'
Smart gate (BD_SMART_GATE): auto-applying 8 pending deterministic schema migrations to a remote-backed database (v66, remote at same version — safe first-mover, concurrent migrators converge; #4516). Run `bd dolt push` after.
{
  "error": "database schema is at v66; this bd requires v74 (8 pending migration(s)), and bd no longer migrates a database without explicit consent",
  "hint": "Operator decision required: this database is at schema v66 and this bd requires v74. Migrating is ONE-WAY — bd releases built for an older schema refuse the migrated database, and whether one still has to open it is not observable from this process. Do NOT auto-run the migration or set a consent environment variable to get past this refusal: surface migrate_consent.options to the operator and let them choose.",
  "migrate_consent": {
    "current_version": 66,
    "human_decision_required": true,
    "options": [
      {
        "commands": [
          "bd migrate schema"
        ],
        "id": "migrate",
        "risk": "one-way: v66 -\u003e v74; bd releases built for an older schema refuse the migrated database",
        "when": "the operator chooses to upgrade this database, and nothing that still opens it runs a bd release built for an older schema (confirmed with the operator)"
      },
      {
        "commands": [],
        "id": "keep",
        "risk": "none to the database; this bd release refuses it until it is migrated, so keep using the release that matches it",
        "when": "something still has to open this database with a bd release built for schema v66"
      }
    ],
    "pending": 8,
    "required_version": 74,
    "severity": "blocking"
  },
  "schema_version": 1
}
JSON
  printf '%s\n' "$CANARY"; } > "$TMP/refusal-json"
{ cat <<'TEXT'
Smart gate (BD_SMART_GATE): auto-applying 8 pending deterministic schema migrations to a remote-backed database (v66, remote at same version — safe first-mover, concurrent migrators converge; #4516). Run `bd dolt push` after.
This database is at schema v66; this bd release uses schema v74.
bd no longer upgrades a database automatically (see the release notes).

  To upgrade this database (one-way; older bd releases cannot read it):
      bd migrate schema

  To keep the current schema, keep using the bd release that created it.

  Scripted/CI consent: BD_ALLOW_MIGRATE=1 bd <command>
TEXT
  printf '%s\n' "$CANARY"; } > "$TMP/refusal-text"
printf 'Error: no beads database found\n%s\n' "$CANARY" > "$TMP/refusal-other"

cat > "$TMP/bin/bd" <<'FAKE'
#!/usr/bin/env bash
case "$1" in
  --version|version) printf 'bd version 1.4.0 (test)\n'; exit 0 ;;
esac
if [ "$1 ${2:-}" = "config set" ]; then
  shift 2; printf '%s\n' "$*" >>"${BSP_SETLOG:-/dev/null}"
fi
case "${BSP_REFUSE:-}" in
  json)  case "$1" in memories*) cat "$BSP_DIR/refusal-json" >&2 ;; *) cat "$BSP_DIR/refusal-text" >&2 ;; esac ;;
  text)  cat "$BSP_DIR/refusal-text" >&2 ;;
  other) cat "$BSP_DIR/refusal-other" >&2 ;;
  *) exit 0 ;;
esac
exit 1
FAKE
chmod +x "$TMP/bin/bd"
export BSP_DIR="$TMP" BSP_SETLOG="$TMP/setlog" XDG_RUNTIME_DIR="$TMP/run" HOME="$TMP/home"
: > "$BSP_SETLOG"
BASEPATH="$PATH"
NOTICE='do NOT run `bd migrate schema`'
PERSON='Back up first, then run'
# Exact fixed copy (brief, "Exact copy"), written out here on purpose so a
# hook-side edit to the text is caught.
FULL_NOTICE='bd is installed but refuses this project'"'"'s beads database until bd'"'"'s one-way schema migration runs. That is the user'"'"'s decision: do NOT run `bd migrate schema` or `bd migrate --force`, and do NOT set `BD_ALLOW_MIGRATE` / `BD_ALLOW_REMOTE_MIGRATE`. Tell the user, and use the project-init skill for the backup-first upgrade steps.'
FULL_PERSON='beads: bd refuses this project'"'"'s database until its one-way schema migration runs. Back up first, then run `bd migrate schema` yourself if you choose to upgrade (project-init has the steps).'

fail() { echo "FAIL: $*"; exit 1; }
n=0
# run_case <name> <refuse> <path> <flag-or-env...>: sets OUT, ERR; asserts exit 0 + canary absent
run_case() {
  local name="$1" refuse="$2" p="$3"; shift 3
  n=$((n+1)); local w="$TMP/w$n"; mkdir -p "$w/.beads"; : > "$BSP_SETLOG"
  ( cd "$w" && printf '{"session_id":"sr-%s-%s","source":"startup"}' "$name" "$n" \
      | env PATH="$p" BSP_REFUSE="$refuse" "$@" > "$TMP/out" 2> "$TMP/err" ) \
    || fail "$name: hook exited non-zero"
  OUT=$(cat "$TMP/out"); ERR=$(cat "$TMP/err"); WS="$w"
  case "$OUT$ERR" in *"$CANARY"*) fail "$name: bd stderr leaked into output" ;; esac
}
PB="$TMP/bin:$BASEPATH"

# 1. JSON-form refusal, Claude dialect
run_case claude json "$PB" CLAUDE_PLUGIN_ROOT=x bash "$HOOK"
ctx=$(printf '%s' "$OUT" | jq -r .hookSpecificOutput.additionalContext)
case "$ctx" in *"$NOTICE"*) ;; *) fail "claude: notice missing from additionalContext" ;; esac
case "$ctx" in *"$FULL_NOTICE"*) ;; *) fail "claude: full notice copy missing from additionalContext" ;; esac
msg=$(printf '%s' "$OUT" | jq -r .systemMessage)
case "$msg" in *"$PERSON"*) ;; *) fail "claude: person line missing from systemMessage" ;; esac
[ "$msg" = "$FULL_PERSON" ] || fail "claude: systemMessage is not exactly the full person line"

[ -e "$WS/.beads/PRIME.md" ] && fail "claude: PRIME.md written on a schema refusal"
grep -q 'prime.max-memories' "$BSP_SETLOG" && fail "claude: cap set on a schema refusal"

# 1b. the notice is in the first text only: the memories say nothing, on either stream
for form in json text; do
  run_case "memories-$form" "$form" "$PB" CLAUDE_PLUGIN_ROOT=x bash "$HOOK" --memories
  [ "$OUT$ERR" = "{}" ] || fail "memories, $form form: not an empty object: $OUT$ERR"
done

# 2. emit-plain + Cursor carry the notice; person line on stderr
run_case plain json "$PB" bash "$HOOK" --emit-plain
case "$OUT" in *"$NOTICE"*) ;; *) fail "plain: notice missing" ;; esac
case "$OUT" in *"$FULL_NOTICE"*) ;; *) fail "plain: full notice copy missing" ;; esac
case "$ERR" in *"$PERSON"*) ;; *) fail "plain: person line missing on stderr" ;; esac
case "$ERR" in *"$FULL_PERSON"*) ;; *) fail "plain: full person line missing on stderr" ;; esac
run_case cursor json "$PB" CURSOR_PLUGIN_ROOT=x bash "$HOOK"
ctx=$(printf '%s' "$OUT" | jq -r .additional_context)
case "$ctx" in *"$NOTICE"*) ;; *) fail "cursor: notice missing" ;; esac
case "$ctx" in *"$FULL_NOTICE"*) ;; *) fail "cursor: full notice copy missing" ;; esac

# 3. text-form-only refusal is detected
run_case text text "$PB" bash "$HOOK" --emit-plain
case "$OUT" in *"$NOTICE"*) ;; *) fail "text form: notice missing" ;; esac

# 4. unrelated bd failure: no notice, today's net behaviour
run_case other other "$PB" bash "$HOOK" --emit-plain
case "$OUT" in *"$NOTICE"*) fail "other failure produced the notice" ;; esac
case "$ERR" in *"$PERSON"*) fail "other failure produced the person line" ;; esac
[ -f "$WS/.beads/PRIME.md" ] || fail "other failure: PRIME.md net not written"
grep -q 'prime.max-memories' "$BSP_SETLOG" || fail "other failure: prime.max-memories cap not set"

# 5. no bd on PATH: no notice
BASH_BIN=$(command -v bash)
run_case nobd json "$TMP/nobd:/usr/bin:/bin" "$BASH_BIN" "$HOOK" --emit-plain
case "$OUT" in *"$NOTICE"*) fail "no bd: notice present" ;; esac

# 6. sourced unit checks
# shellcheck disable=SC1090
( BSP_SOURCED=1 . "$HOOK"
  bsp_is_schema_refusal "$(cat "$TMP/refusal-json")" || exit 11
  bsp_is_schema_refusal "$(cat "$TMP/refusal-text")" || exit 12
  # The same two forms from bd 1.5.1, on a store that 1.4 made
  bsp_is_schema_refusal 'This database is at schema v74; this bd release uses schema v75.
  To upgrade this database (one-way; older bd releases cannot read it):
      bd migrate schema' || exit 15
  bsp_is_schema_refusal '{"error": "database schema is at v74; this bd requires v75 (1 pending migration(s))",
  "migrate_consent": {"human_decision_required": true, "options": [{"commands": ["bd migrate schema"]}]}}' || exit 16
  ! bsp_is_schema_refusal "Error: no beads database found" || exit 13
  ! bsp_is_schema_refusal "bd migrate schema" || exit 14 ) \
  || fail "bsp_is_schema_refusal unit check (exit $?)"

# 7. Claude dialect with bd's own prime hook also registered: one systemMessage,
#    refusal line first, a single newline, then the duplicate notice
mkdir -p "$TMP/own/.claude"
printf '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"bd prime --hook-json"}]}]}}\n' > "$TMP/own/.claude/settings.json"
run_case ownhook json "$PB" CLAUDE_PROJECT_DIR="$TMP/own" CLAUDE_PLUGIN_ROOT=x bash "$HOOK"
msg=$(printf '%s' "$OUT" | jq -r .systemMessage)
first=${msg%%$'\n'*}; rest=${msg#*$'\n'}
[ "$first" = "$FULL_PERSON" ] || fail "own hook: refusal line is not first in systemMessage"
case "$rest" in "notice: bd's own SessionStart hook (bd prime)"*) ;; *) fail "own hook: duplicate notice does not follow the refusal line" ;; esac
case "$rest" in *$'\n'*) fail "own hook: more than one newline in systemMessage" ;; esac

# 8. an inherited bsp_person_shown must not suppress the non-Claude stderr line
run_case inherited json "$PB" bsp_person_shown=1 bash "$HOOK" --emit-plain
case "$ERR" in *"$FULL_PERSON"*) ;; *) fail "inherited bsp_person_shown suppressed the stderr person line" ;; esac

echo "PASS: schema refusal notice"
