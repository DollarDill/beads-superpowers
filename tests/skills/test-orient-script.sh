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

# bd absent: visible SKIP, still exits 0
out2=$(PATH="/usr/bin:/bin" bash "$SCRIPT")
echo "$out2" | grep -q "SKIP" || { echo "FAIL: no visible SKIP without bd"; exit 1; }
echo "PASS: orient.sh"
