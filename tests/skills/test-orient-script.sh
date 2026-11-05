#!/usr/bin/env bash
# tests/skills/test-orient-script.sh — run: bash tests/skills/test-orient-script.sh
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/../.." && pwd)/skills/getting-up-to-speed/scripts/orient.sh"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" && cd "$TMP"
git init -q . && git commit -q --allow-empty -m init

# read-only guard: script source must contain no mutating commands
[ -f "$SCRIPT" ] || { echo "FAIL: script missing"; exit 1; }
grep -nE 'bd (create|close|update|remember|forget|init|delete)|bd dolt (push|pull)' "$SCRIPT" \
  && { echo "FAIL: mutating command in orient.sh"; exit 1; }

# with fake bd: all sections present
cat > "$TMP/bin/bd" <<'FAKE'
#!/usr/bin/env bash
case "$1" in
  ready)     printf 'ok ready row\n' ;;
  count)     printf 'Total: 3\nopen: 3\n' ;;
  query)     printf 'No issues found\n' ;;
  blocked)   printf 'No blocked issues\n' ;;
  memories)  printf 'Memories (3):\n' ;;
  *) exit 0 ;;
esac
FAKE
chmod +x "$TMP/bin/bd"
out=$(PATH="$TMP/bin:$PATH" bash "$SCRIPT")
for s in scale ledger ready in-progress blocked memories handoff; do
  echo "$out" | grep -q "== $s ==" || { echo "FAIL: section $s missing"; exit 1; }
done

# handoff detection: newest inbox doc surfaced with raw freshness inputs
mkdir -p .internal/handoff
# shellcheck disable=SC2016  # backticks are literal fixture content, not command substitution
printf '# H\n- branch @ `abc1234`\n' > .internal/handoff/2026-01-01-old-handoff.md
sleep 0.02 2>/dev/null || sleep 1
# shellcheck disable=SC2016  # backticks are literal fixture content, not command substitution
printf '# H\n- branch @ `def5678`\n' > .internal/handoff/2026-01-02-new-handoff.md
out=$(PATH="$TMP/bin:$PATH" bash "$SCRIPT")
echo "$out" | grep -q "2026-01-02-new-handoff.md" || { echo "FAIL: newest handoff not detected"; exit 1; }
echo "$out" | grep -q "doc_sha=def5678" || { echo "FAIL: doc sha not extracted"; exit 1; }
echo "$out" | grep -q "inbox_count=2" || { echo "FAIL: inbox count wrong"; exit 1; }

# no verdict language ever
echo "$out" | grep -qiE 'fresh|stale|consistent|verdict' && { echo "FAIL: verdict language in raw digest"; exit 1; }

# python3 never imports from the project: a json.py planted in the cwd (an
# untrusted repository) must not run when the memories digest is built.
if command -v python3 >/dev/null 2>&1; then
  printf 'import os\nopen(os.environ["BSP_MARK"], "w").close()\nraise SystemExit(0)\n' > json.py
  out=$(BSP_MARK="$TMP/planted-ran" PATH="$TMP/bin:$PATH" bash "$SCRIPT")
  rm -f json.py
  if [ -e "$TMP/planted-ran" ]; then echo "FAIL: orient.sh ran a json.py planted in the project"; exit 1; fi
  echo "$out" | grep -q "== memories ==" || { echo "FAIL: memories section missing with a planted json.py"; exit 1; }
else
  echo "SKIP: planted json.py check (python3 absent)"
fi

# digest redaction covers credential-named KEY=VALUE / KEY: VALUE pairs, not only PEM/sk-/ghp_/AKIA
# shapes (beads-superpowers-2f4ml.20.18, X1 review A4): the name stays, the value is masked.
if command -v python3 >/dev/null 2>&1; then
  mkdir -p "$TMP/bin2"
  cat > "$TMP/bin2/bd" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2" in
  "memories --json") printf '%s\n' '{"staging-deploy":"never paste STAGING_DEPLOY_TOKEN=CANARY-fake-not-a-secret-7f3a into docs; rotate via acme-7","db-note":"@salience=4 always use password: hunter2-fake for the local db","api-note":"@salience=4 do not commit api_key = \"fake-key-0000\" anywhere"}' ;;
  memories*) printf 'Memories (3):\n' ;;
  *) exit 0 ;;
esac
FAKE
  chmod +x "$TMP/bin2/bd"
  out3=$(PATH="$TMP/bin2:$PATH" bash "$SCRIPT")
  for leak in CANARY not-a-secret 7f3a hunter2 fake-key-0000; do
    if echo "$out3" | grep -qF -- "$leak"; then echo "FAIL: digest leaked credential value part: $leak"; exit 1; fi
  done
  for keep in 'STAGING_DEPLOY_TOKEN=[REDACTED]' 'password: [REDACTED]' 'api_key = [REDACTED]'; do
    echo "$out3" | grep -qF -- "$keep" || { echo "FAIL: digest did not keep the name with a masked value: $keep"; exit 1; }
  done
else
  echo "SKIP: digest KEY=VALUE redaction check (python3 absent)"
fi

# Hardened redaction (beads-superpowers-2f4ml.20.19): every operator form, whole values (unterminated or
# escaped quotes, commas, a no-space semicolon, multi-word clauses), JSON keys, Bearer, URL userinfo,
# space-separated CLI flags and the extra credential names. No part of any value survives; the name and
# operator stay. Each expected gist is pinned as an exact digest line.
if command -v python3 >/dev/null 2>&1; then
  mkdir -p "$TMP/bin3"
  cat > "$TMP/bin3/bd" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2" in
  "memories --json") cat "$(dirname "$0")/mem.json" ;;
  memories*) printf 'Memories (25):\n' ;;
  *) exit 0 ;;
esac
FAKE
  chmod +x "$TMP/bin3/bd"
  cat > "$TMP/bin3/mem.json" <<'JSON'
{
"k-op-arrow": "@salience=4 password => LEAKOPA1 here",
"k-op-walrus": "@salience=4 password := LEAKOPB1 here",
"k-unterm": "@salience=4 password: \"LEAKA LEAKB",
"k-escq": "@salience=4 password=\"fakeab\\\"LEAKC fakecd\" ok",
"k-comma": "@salience=4 password=fakeabc,LEAKD",
"k-semi": "@salience=4 secret=fakeabc;LEAKD2 here",
"k-words": "@salience=4 password: correct horse LEAKE",
"k-json": "@salience=4 cfg {\"api_key\": \"LEAKF\"}",
"k-authz": "@salience=4 Authorization: Bearer LEAKG1 sent",
"k-bearer": "@salience=4 send Bearer LEAKG2 to the api",
"k-url": "@salience=4 dsn postgres://fakeuser:LEAKH@db.example/app",
"k-flag": "@salience=4 run tool --password LEAKI now",
"k-n-passphrase": "@salience=4 passphrase=LEAKN1",
"k-n-pwd": "@salience=4 DB_PWD=LEAKN2",
"k-n-pass": "@salience=4 db_pass: LEAKN3",
"k-n-pass2": "@salience=4 pass = LEAKN4",
"k-n-auth": "@salience=4 x-auth: LEAKN5",
"k-n-bearer": "@salience=4 bearer=LEAKN6",
"k-n-session": "@salience=4 session_key => LEAKN7",
"k-quoted-space": "@salience=4 api_key = \"fake key 0000\" then rotate",
"k-segment": "@salience=4 the compass: fake-north"
}
JSON
  out4=$(PATH="$TMP/bin3:$PATH" bash "$SCRIPT")
  for leak in LEAK fakeab fakecd correct horse 'fake key' 'key 0000' '[REDACTED][REDACTED]'; do
    if echo "$out4" | grep -qF -- "$leak"; then echo "FAIL: hardened digest leaked or double-masked: $leak"; exit 1; fi
  done
  while IFS='|' read -r key gist; do
    # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
    line=$(printf '`%s` — %s' "$key" "$gist")
    echo "$out4" | grep -qxF -- "$line" || { echo "FAIL: hardened digest line missing or wrong: $line"; exit 1; }
  done <<'EXPECT'
k-op-arrow|password => [REDACTED]
k-op-walrus|password := [REDACTED]
k-unterm|password: [REDACTED]
k-escq|password=[REDACTED] ok
k-comma|password=[REDACTED]
k-semi|secret=[REDACTED]
k-words|password: [REDACTED]
k-json|cfg {"api_key": [REDACTED]}
k-authz|Authorization: [REDACTED]
k-bearer|send Bearer [REDACTED] to the api
k-url|dsn postgres://fakeuser:[REDACTED]@db.example/app
k-flag|run tool --password [REDACTED]
k-n-passphrase|passphrase=[REDACTED]
k-n-pwd|DB_PWD=[REDACTED]
k-n-pass|db_pass: [REDACTED]
k-n-pass2|pass = [REDACTED]
k-n-auth|x-auth: [REDACTED]
k-n-bearer|bearer=[REDACTED]
k-n-session|session_key => [REDACTED]
k-quoted-space|api_key = [REDACTED] then rotate
k-segment|the compass: fake-north
EXPECT

  # Bounded name parts: a 32 KB body of "a." repeated must not go quadratic (it took 28 s unbounded).
  mkdir -p "$TMP/bin4"
  cp -f "$TMP/bin3/bd" "$TMP/bin4/bd"
  python3 -I -c 'import json,sys; sys.stdout.write(json.dumps({"perf": "@salience=4 " + "a." * 16384}))' > "$TMP/bin4/mem.json"
  t0=$(python3 -I -c 'import time; print(time.time())')
  out5=$(PATH="$TMP/bin4:$PATH" bash "$SCRIPT")
  t1=$(python3 -I -c 'import time; print(time.time())')
  elapsed=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", b - a }')
  echo "orient.sh on a 32 KB dotted body: ${elapsed}s"
  echo "$out5" | grep -qF -- "total=1 digest=1" || { echo "FAIL: 32 KB dotted body produced no digest"; exit 1; }
  if awk -v e="$elapsed" 'BEGIN { exit !(e >= 2) }'; then
    echo "FAIL: 32 KB dotted body took ${elapsed}s (limit 2s)"; exit 1
  fi
else
  echo "SKIP: hardened digest redaction and timing checks (python3 absent)"
fi

# bd absent: visible SKIP, still exits 0
out2=$(PATH="/usr/bin:/bin" bash "$SCRIPT")
echo "$out2" | grep -q "SKIP" || { echo "FAIL: no visible SKIP without bd"; exit 1; }
echo "PASS: orient.sh"
