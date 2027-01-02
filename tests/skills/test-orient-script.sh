#!/usr/bin/env bash
# tests/skills/test-orient-script.sh — run: bash tests/skills/test-orient-script.sh
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/../.." && pwd)/skills/getting-up-to-speed/scripts/orient.sh"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" && cd "$TMP"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t; git init -q . && git commit -q --allow-empty -m init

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
  grep -q "== $s ==" < <(echo "$out") || { echo "FAIL: section $s missing"; exit 1; }
done

# handoff detection: newest inbox doc surfaced with raw freshness inputs
mkdir -p .internal/handoff
# shellcheck disable=SC2016  # backticks are literal fixture content, not command substitution
printf '# H\n- branch @ `abc1234`\n' > .internal/handoff/2026-01-01-old-handoff.md
sleep 0.02 2>/dev/null || sleep 1
# shellcheck disable=SC2016  # backticks are literal fixture content, not command substitution
printf '# H\n- branch @ `def5678`\n' > .internal/handoff/2026-01-02-new-handoff.md
out=$(PATH="$TMP/bin:$PATH" bash "$SCRIPT")
grep -q "2026-01-02-new-handoff.md" < <(echo "$out") || { echo "FAIL: newest handoff not detected"; exit 1; }
grep -q "doc_sha=def5678" < <(echo "$out") || { echo "FAIL: doc sha not extracted"; exit 1; }
grep -q "inbox_count=2" < <(echo "$out") || { echo "FAIL: inbox count wrong"; exit 1; }

# no verdict language ever
grep -qiE 'fresh|stale|consistent|verdict' < <(echo "$out") && { echo "FAIL: verdict language in raw digest"; exit 1; }

# python3 never imports from the project: a json.py planted in the cwd (an
# untrusted repository) must not run when the memories digest is built.
if command -v python3 >/dev/null 2>&1; then
  printf 'import os\nopen(os.environ["BSP_MARK"], "w").close()\nraise SystemExit(0)\n' > json.py
  out=$(BSP_MARK="$TMP/planted-ran" PATH="$TMP/bin:$PATH" bash "$SCRIPT")
  rm -f json.py
  if [ -e "$TMP/planted-ran" ]; then echo "FAIL: orient.sh ran a json.py planted in the project"; exit 1; fi
  grep -q "== memories ==" < <(echo "$out") || { echo "FAIL: memories section missing with a planted json.py"; exit 1; }
else
  echo "SKIP: planted json.py check (python3 absent)"
fi

# Digest credential withholding (beads-superpowers-2f4ml.20.19): a memory whose body may hold a
# credential prints no gist at all, only a pointer; masking by shape kept leaking new shapes.
if command -v python3 >/dev/null 2>&1; then
  DATA="$(cd "$(dirname "$SCRIPT")/../../.." && pwd)/tests/skills/orient-digest-data"
  # One fake bd serves mem.json from its own directory; each check gets its own copy.
  fake_bd() {
    mkdir -p "$1"
    cat > "$1/bd" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2" in
  "memories --json") cat "$(dirname "$0")/mem.json" ;;
  memories*) printf 'Memories:\n' ;;
  *) exit 0 ;;
esac
FAKE
    chmod +x "$1/bd"
  }

  # (T1) Every credential shape is withheld: each memory prints exactly the withheld pointer line
  # naming its key, and no fragment of any value appears anywhere in the output.
  t1_check() {  # $1 = orient.sh to run; prints failures, returns 1 on any
    local t1out
    t1out=$(PATH="$TMP/bin-t1:$PATH" bash "$1")
    # shellcheck disable=SC2016  # backticks are the literal digest line format inside the Python source
    printf '%s\n' "$t1out" | python3 -I -c '
import json, sys
mem = json.load(open(sys.argv[1], encoding="utf-8"))
out = sys.stdin.read()
lines = set(out.splitlines())
bad = 0
for k in mem:
    want = "`%s` — [gist withheld: may hold a credential; bd recall %s]" % (k, k)
    if want not in lines:
        bad += 1
        print("FAIL: T1 withheld line missing for " + k)
for frag in ("LEAK", "CANARY", "hunter2", "fake-key", "fakeab", "fakecd", "REDACTED"):
    if frag in out:
        bad += 1
        print("FAIL: T1 output contains " + frag)
n = sum(1 for ln in out.splitlines() if ln.endswith("]") and "[gist withheld: may hold a credential; bd recall " in ln)
print("T1 withheld=%d of %d" % (n, len(mem)))
sys.exit(1 if bad else 0)
' "$DATA/credential-memories.json"
  }
  fake_bd "$TMP/bin-t1"
  cp -f "$DATA/credential-memories.json" "$TMP/bin-t1/mem.json"
  if ! t1_check "$SCRIPT"; then echo "FAIL: T1 a credential shape was not withheld"; exit 1; fi

  # (T1k) A credential in the memory KEY: the whole line is withheld and no key text prints, even
  # when the body holds no indicator. Classification still reads the body, so the counts stand.
  fake_bd "$TMP/bin-t1k"
  cp -f "$DATA/credential-keys.json" "$TMP/bin-t1k/mem.json"
  t1kout=$(PATH="$TMP/bin-t1k:$PATH" bash "$SCRIPT")
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  kline='`` — [memory withheld: key may hold a credential; run bd memories to review]'
  kn=$(printf '%s\n' "$t1kout" | grep -cxF -- "$kline" || true)
  echo "T1k key-withheld=$kn of 11"
  if [ "$kn" != 11 ]; then echo "FAIL: T1k a credential-bearing key was not withheld"; exit 1; fi
  for frag in LEAK hunter2 prod-db-password api-token tick-pass; do
    if grep -qF -- "$frag" < <(printf '%s\n' "$t1kout"); then echo "FAIL: T1k output contains $frag"; exit 1; fi
  done
  grep -qxF -- "total=11 digest=11 hazard=2" < <(printf '%s\n' "$t1kout") || { echo "FAIL: T1k counts changed"; exit 1; }

  # (T2) Memories with no credential word print exactly as bbeac1c printed them (the gist, ordering,
  # truncation, the counts line). The two bare sk-/ghp_ shapes bbeac1c masked are now withheld:
  # a _SECRET match on the normalized body withholds the gist (beads-superpowers-2f4ml.20.19, A2).
  fake_bd "$TMP/bin-t2"
  cat > "$TMP/bin-t2/mem.json" <<'JSON'
{
"guards-first": "always run just guards before committing",
"no-add-all": "never use git add -A; stage explicit paths",
"correction-ff-only": "the release cut is a fast-forward merge from dev to main",
"long-hazard": "never edit the plugin cache directly because the symlink to this repo is what makes skill edits visible without a reinstall step",
"ticks": "do not wrap `just check` output — it is the evidence",
"lesson-docs-site": "the docs site builds from another repo",
"backstop-sk": "never paste sk-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA into chat",
"correction-backstop-ghp": "rotate ghp_AAAAAAAAAAAAAAAAAAAAAAAAA after use"
}
JSON
  t2out=$(PATH="$TMP/bin-t2:$PATH" bash "$SCRIPT" | sed -n '/^== memories ==$/,/^== handoff ==$/p')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  t2want='== memories ==
`backstop-sk` — [gist withheld: may hold a credential; bd recall backstop-sk]
`guards-first` — always run just guards before committing
`long-hazard` — never edit the plugin cache directly because the symlink to this repo is what…
`no-add-all` — never use git add -A; stage explicit paths
`ticks` — do not wrap just check output - it is the evidence
`correction-backstop-ghp` — [gist withheld: may hold a credential; bd recall correction-backstop-ghp]
`correction-ff-only` — the release cut is a fast-forward merge from dev to main
total=8 digest=7 hazard=5
== handoff =='
  if [ "$t2out" != "$t2want" ]; then
    echo "FAIL: T2 non-credential digest changed from bbeac1c output"; diff <(printf '%s\n' "$t2want") <(printf '%s\n' "$t2out"); exit 1
  fi

  # (T2b) pass, sess and auth count only in a credential context: ordinary prose that uses them
  # (tests pass, session, author, bypass, passing) prints its gist unchanged.
  fake_bd "$TMP/bin-t2b"
  cat > "$TMP/bin-t2b/mem.json" <<'JSON'
{
"correction-p-tests": "tests pass on main",
"correction-p-session": "every session ends with land the plane",
"correction-p-author": "the author of ADR-0049",
"correction-p-bypass-first": "bypass the cache",
"correction-p-passing": "passing suite"
}
JSON
  t2bout=$(PATH="$TMP/bin-t2b:$PATH" bash "$SCRIPT" | sed -n '/^== memories ==$/,/^== handoff ==$/p')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  t2bwant='== memories ==
`correction-p-author` — the author of ADR-0049
`correction-p-bypass-first` — bypass the cache
`correction-p-passing` — passing suite
`correction-p-session` — every session ends with land the plane
`correction-p-tests` — tests pass on main
total=5 digest=5 hazard=0
== handoff =='
  if [ "$t2bout" != "$t2bwant" ]; then
    echo "FAIL: T2b ordinary pass/sess/auth prose was withheld or changed"; diff <(printf '%s\n' "$t2bwant") <(printf '%s\n' "$t2bout"); exit 1
  fi

  # (T2c) Near misses print unchanged: hyphenated words that contain sk-, a webhook host named
  # without a path, curl flags with no u. The gist-path _SECRET mask stays as the backstop for a
  # token the normalized check cannot see: NFKC turns the superscript before sk_live_ into a digit.
  # The backtick inside the second token is stripped before masking, so it cannot split the token.
  fake_bd "$TMP/bin-t2c"
  cat > "$TMP/bin-t2c/mem.json" <<'JSON'
{
"n-task": "always run the task-scheduler-cleanup-for-runners job",
"n-ask": "never ask-the-user-before-every-single-step-please",
"correction-n-webhook-word": "the hooks.slack.com/services endpoint is configured by ops",
"n-keyboard": "do not edit the keyboard layout file",
"correction-n-curl-plain": "run curl -sSL https://h.example/install.sh",
"correction-v-backstop-sup": "use ²sk_live_LEAKfake0abcdefgh for ci",
"correction-v-backstop-tick": "use ²sk_live_LEAK`fake0abcdefgh for ci"
}
JSON
  t2cout=$(PATH="$TMP/bin-t2c:$PATH" bash "$SCRIPT" | sed -n '/^== memories ==$/,/^== handoff ==$/p')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  t2cwant='== memories ==
`n-ask` — never ask-the-user-before-every-single-step-please
`n-keyboard` — do not edit the keyboard layout file
`n-task` — always run the task-scheduler-cleanup-for-runners job
`correction-n-curl-plain` — run curl -sSL https://h.example/install.sh
`correction-n-webhook-word` — the hooks.slack.com/services endpoint is configured by ops
`correction-v-backstop-sup` — use ²[REDACTED] for ci
`correction-v-backstop-tick` — use ²[REDACTED] for ci
total=7 digest=7 hazard=3
== handoff =='
  if [ "$t2cout" != "$t2cwant" ]; then
    echo "FAIL: T2c a near miss changed or the backstop did not mask"; diff <(printf '%s\n' "$t2cwant") <(printf '%s\n' "$t2cout"); exit 1
  fi

  # The digest text of a fake store: run_digest <name> <json>.
  run_digest() {
    fake_bd "$TMP/bin-$1"
    printf '%s\n' "$2" > "$TMP/bin-$1/mem.json"
    PATH="$TMP/bin-$1:$PATH" bash "$SCRIPT" | sed -n '/^== memories ==$/,/^== handoff ==$/p'
  }

  # The kind of a memory is the start of its name: warnings, then correction-, then preference-.
  plain='{"lesson-a": "always x", "correction-b": "use y", "preference-c": "short replies", "lesson-d": "z is in w"}'
  marked='{"lesson-a": "@type=lesson @created=2026-01-01 @salience=5 always x",
    "correction-b": "@type=correction @created=2026-01-01 @salience=5 use y",
    "preference-c": "@type=preference @created=2026-01-01 @salience=5 short replies",
    "lesson-d": "@type=lesson @created=2026-01-01 @salience=5 z is in w"}'
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  want='== memories ==
`lesson-a` — always x
`correction-b` — use y
`preference-c` — short replies
total=4 digest=3 hazard=1
== handoff =='
  got=$(run_digest order "$plain")
  if [ "$got" != "$want" ]; then
    echo "FAIL: order_by_name"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"); exit 1
  fi
  echo "PASS: order_by_name"
  # Old marks stay in users' stores, and change nothing.
  got_marked=$(run_digest marked "$marked")
  if [ "$got_marked" != "$got" ]; then
    echo "FAIL: marks_change_nothing"; diff <(printf '%s\n' "$got") <(printf '%s\n' "$got_marked"); exit 1
  fi
  # The same with blank space and a new line before the marks.
  got_blank=$(run_digest blank "${marked//\"@type=/\"\\n  @type=}")
  if [ "$got_blank" != "$got" ]; then
    echo "FAIL: marks_change_nothing, leading blank space"; diff <(printf '%s\n' "$got") <(printf '%s\n' "$got_blank"); exit 1
  fi
  echo "PASS: marks_change_nothing"
  # A memory that is out of date is counted and not listed, as at the session start.
  got=$(run_digest outdated '{"lesson-a": "[superseded 2026-01-01 by x] never do y",
    "correction-b": "@type=correction @salience=5 [superseded 2026-01-01 by x] never do y",
    "preference-c": "[Superseded 2026-01-01 by x] short replies",
    "lesson-d": "\n  @type=lesson @salience=5 [superseded 2026-01-01 by x] never do y"}')
  want='== memories ==
total=4 digest=0 hazard=0
== handoff =='
  if [ "$got" != "$want" ]; then
    echo "FAIL: out_of_date"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"); exit 1
  fi
  echo "PASS: out_of_date"

  # A credential hint that stands only in the old marks hides the memory too: the marks are
  # removed from what prints, never from what the filter reads. In the last two, a run of blanks
  # splits the hint between the mark and the text.
  got=$(run_digest in-marks '{"correction-a": "@tags=mysql run it with -pLEAKone",
    "correction-b": "\n@tags=mysql run it with -pLEAKtwo",
    "correction-c": "\n@tags=curl use -u bob:LEAKthree",
    "correction-d": "@tags=password:LEAKfour plain body",
    "correction-e": "@tags=api   key LEAKfive",
    "correction-f": "@tags=pass\n\n         : LEAKsix"}')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  want='== memories ==
`correction-a` — [gist withheld: may hold a credential; bd recall correction-a]
`correction-b` — [gist withheld: may hold a credential; bd recall correction-b]
`correction-c` — [gist withheld: may hold a credential; bd recall correction-c]
`correction-d` — [gist withheld: may hold a credential; bd recall correction-d]
`correction-e` — [gist withheld: may hold a credential; bd recall correction-e]
`correction-f` — [gist withheld: may hold a credential; bd recall correction-f]
total=6 digest=6 hazard=0
== handoff =='
  if [ "$got" != "$want" ] || grep -qF LEAK < <(printf '%s\n' "$got"); then
    echo "FAIL: credential_in_marks"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"); exit 1
  fi
  echo "PASS: credential_in_marks"

  # A hint in the name and the value in the text hide the text too, with and without old marks
  # between them. The name still shows. Only a warning lists a lesson, so lesson-docker-login stays out.
  got=$(run_digest in-name '{"correction-mysql": "run it with -pLEAKaa",
    "correction-curl-the-api": "use -u bob:LEAKbb",
    "correction-redis-cli": "add -a LEAKcc",
    "lesson-docker-login": "use -p LEAKdd",
    "lesson-docker-push": "never use -p LEAKee",
    "correction-the-api": "@tags=x @salience=4 key LEAKff",
    "correction-podman": "@tags=x use -p LEAKgg",
    "correction-a-mysql": "@tags=-p LEAKhh",
    "correction-api": "@tags=` key LEAKii",
    "correction-x-api": "@tags=x\u00a0key LEAKll",
    "correction-y-api": "@tags=\u00a0x key LEAKjj",
    "correction-z-api": "@tags= key LEAKkk"}')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  want='== memories ==
`lesson-docker-push` — [gist withheld: may hold a credential; bd recall lesson-docker-push]
`correction-a-mysql` — [gist withheld: may hold a credential; bd recall correction-a-mysql]
`correction-api` — [gist withheld: may hold a credential; bd recall correction-api]
`correction-curl-the-api` — [gist withheld: may hold a credential; bd recall correction-curl-the-api]
`correction-mysql` — [gist withheld: may hold a credential; bd recall correction-mysql]
`correction-podman` — [gist withheld: may hold a credential; bd recall correction-podman]
`correction-redis-cli` — [gist withheld: may hold a credential; bd recall correction-redis-cli]
`correction-the-api` — [gist withheld: may hold a credential; bd recall correction-the-api]
`correction-x-api` — [gist withheld: may hold a credential; bd recall correction-x-api]
`correction-y-api` — [gist withheld: may hold a credential; bd recall correction-y-api]
`correction-z-api` — [gist withheld: may hold a credential; bd recall correction-z-api]
total=12 digest=11 hazard=1
== handoff =='
  if [ "$got" != "$want" ]; then
    echo "FAIL: hint_in_name"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"); exit 1
  fi
  echo "PASS: hint_in_name"

  # The name labels the value. At its end, key, keys, pass, auth or sid hides any text. As a whole
  # part inside the name, it hides a text of one word, whatever marks or blanks stand around it.
  got=$(run_digest label '{"correction-smtp-pass": "LEAKaa",
    "correction-proxy-AUTH": "use LEAKbb for it",
    "correction-smtp-pass-staging": "LEAKcc",
    "correction-stripe-key-live": "@tags=x @salience=4\n `LEAKdd` \n",
    "correction-wifi_Keys.office": "\u00a0 LEAKee",
    "correction-pass-for-smtp": "@tags= LEAKff",
    "correction-php-sid-x": "@tags=\u00a0x LEAKgg",
    "correction-pass-tick": "` LEAKhh"}')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  if [ "$(grep -c '^`correction-.*` — \[gist withheld' < <(printf '%s\n' "$got"))" != 8 ] || grep -qF LEAK < <(printf '%s\n' "$got"); then
    echo "FAIL: name_labels_the_value"; printf '%s\n' "$got"; exit 1
  fi
  echo "PASS: name_labels_the_value"
  # Such a word is common in a name. A text of more words still shows, and so does one word
  # after a name in which the letters are only a piece of a part.
  got=$(run_digest ordinary-names '{"lesson-tests-pass-only-with-the-flag": "always add the race flag",
    "correction-key-order-is-stable": "the order of the fields never changes",
    "correction-smtp-pass-staging": "it is kept in the vault",
    "correction-keyboard-layout": "qwerty"}')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  want='== memories ==
`correction-key-order-is-stable` — the order of the fields never changes
`lesson-tests-pass-only-with-the-flag` — always add the race flag
`correction-keyboard-layout` — qwerty
`correction-smtp-pass-staging` — it is kept in the vault
total=4 digest=4 hazard=2
== handoff =='
  if [ "$got" != "$want" ]; then
    echo "FAIL: ordinary_names_show"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"); exit 1
  fi
  echo "PASS: ordinary_names_show"

  # An agent types names into a terminal, and a line break in one fakes a section. So a name that
  # is not plain, or is over 200 characters, prints no name and no text, and is still counted.
  # The credential line wins when a name is both: the 11 names of T1k hold some of those.
  long=$(printf 'a%.0s' {1..189})   # with "correction-", 200 characters
  got=$(run_digest not-plain '{"correction-$(touch PWNED)": "SHOWN one",
    "correction-b\n== handoff ==\npath=SHOWN": "SHOWN two",
    "correction-it'"'"'s": "SHOWN three",
    "correction-end\n": "SHOWN four",
    "-correction": "never SHOWN five",
    "correction-'"$long"'": "a long name",
    "correction-'"$long"'a": "SHOWN six",
    "correction-a.b_c-1": "a plain name"}')
  # shellcheck disable=SC2016  # backticks are the literal digest line format, not command substitution
  odd='`` — [memory withheld: its name is not plain; run bd memories to review]'
  want="== memories ==
$odd
$odd
\`correction-a.b_c-1\` — a plain name
\`correction-$long\` — a long name
$odd
$odd
$odd
$odd
total=8 digest=8 hazard=1
== handoff =="
  if [ "$got" != "$want" ]; then
    echo "FAIL: name_not_plain"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"); exit 1
  fi
  echo "PASS: name_not_plain"

  # (T2d) The list hides and shows the same as the start.
  fake_bd "$TMP/bin-t2d"
  if ! PATH="$TMP/bin-t2d:$PATH" python3 -I - "$SCRIPT" "$TMP/bin-t2d/mem.json" "$DATA/more-shapes.json" <<'PY'
import json, re, subprocess, sys
def digest(mem):
    with open(sys.argv[2], "w", encoding="utf-8") as fh: json.dump(mem, fh, ensure_ascii=False)
    out = subprocess.run(["bash", sys.argv[1]], capture_output=True, text=True).stdout
    return out.split("== memories ==\n")[1].rsplit("== handoff ==", 1)[0].splitlines()
bad = 0
# tests/hooks/test-memory-text.sh reads the same shapes, so that the start and the list hide the same.
fill = lambda t: re.sub(r"<([hld]?)(\d+)>", lambda m: ({"h": "1ea47c09", "l": "leak7qx2nd9vw4", "d": "le4k-q_", "": "Leak7Qx2Nd9Vw4"}[m[1]] * 13)[:int(m[2])], t)
with open(sys.argv[3], encoding="utf-8") as fh: shapes = json.load(fh)
for kind, texts in shapes.items():
    got = "\n".join(digest({"correction-%d" % i: fill(t) for i, t in enumerate(texts)}))
    for i, t in enumerate(texts):
        if ("`correction-%d` — [gist withheld" % i in got) != (kind == "hidden"):
            bad = 1; print("FAIL: T2d %s: not %s" % (t, kind))
withheld = {
    "correction-smtp-pass-test": "\u034f x7q",
    "correction-smtp-pass-dev": "\ufe0f x7q",
    "correction-smtp-pass-prod": "\u200b x7q",
    "correction-t-api": "`@tags=x key x7q",
    "correction-v-api": "\u200b@tags=x key x7q",
}
got = digest(withheld)
for k in withheld:
    if "`%s` — [gist withheld: may hold a credential; bd recall %s]" % (k, k) not in got:
        bad = 1; print("FAIL: T2d not withheld: " + k)
sys.exit(bad)
PY
  then echo "FAIL: T2d"; exit 1; fi

  # (T3) Linear time: 32 KB bodies finish in under 2 s each. Timed and compared in Python, so a
  # comma-decimal locale cannot make the comparison vacuous; a crash fails on the missing total= line.
  fake_bd "$TMP/bin-t3"
  if ! python3 -I - "$SCRIPT" "$TMP/bin-t3" <<'PY'
import json, os, subprocess, sys, time
script, bindir = sys.argv[1], sys.argv[2]
env = dict(os.environ, PATH=bindir + os.pathsep + os.environ["PATH"])
bad = 0
for name, unit in (("a.", "a."), ("token.", "token."), ("pass ", "pass "), ("sk-x", "sk-x"), ("`", "`"), ("sk-a-", "sk-a-")):
    body = unit * (32768 // len(unit))
    with open(os.path.join(bindir, "mem.json"), "w", encoding="utf-8") as fh:
        json.dump({"correction-perf": body}, fh)
    t0 = time.perf_counter()
    try:
        out = subprocess.run(["bash", script], capture_output=True, text=True, env=env, timeout=30).stdout
    except subprocess.TimeoutExpired:
        out = ""
        print("FAIL: T3 %r body hung past the 30 s timeout" % name)
    dt = time.perf_counter() - t0
    print("orient.sh on a 32 KB %r body: %.2fs" % (name, dt))
    if "total=1 digest=1" not in out:
        bad += 1
        print("FAIL: T3 %r body produced no total=1 digest=1 line" % name)
    if dt >= 2.0:
        bad += 1
        print("FAIL: T3 %r body took %.2fs (limit 2s)" % (name, dt))
sys.exit(1 if bad else 0)
PY
  then echo "FAIL: T3 timing"; exit 1; fi

  # (T4) Mutation: with the detector call removed, or narrowed to one word, T1 must fail.
  if ! python3 -I - "$SCRIPT" "$TMP" <<'PY'
import sys
src = open(sys.argv[1], encoding="utf-8").read()
anchor = "any(_cred(re.sub(r\"\\s+\",\" \",k+\" \"+t)) for t in texts)"
if src.count(anchor) != 1:
    sys.exit("FAIL: T4 anchor %r not found exactly once" % anchor)
for name, repl in (("nocall", "False"), ("oneword", "\"password\" in body.lower()")):
    open("%s/orient-%s.sh" % (sys.argv[2], name), "w", encoding="utf-8").write(src.replace(anchor, repl))
PY
  then echo "FAIL: T4 could not build mutants"; exit 1; fi
  for mut in nocall oneword; do
    if t1_check "$TMP/orient-$mut.sh" >/dev/null; then
      echo "FAIL: T4 mutant $mut still passes T1"; exit 1
    fi
    echo "T4 mutant $mut fails T1 (as required)"
  done
else
  echo "SKIP: digest credential withholding checks (python3 absent)"
fi

# bd absent: visible SKIP, still exits 0
out2=$(PATH="/usr/bin:/bin" bash "$SCRIPT")
grep -q "SKIP" < <(echo "$out2") || { echo "FAIL: no visible SKIP without bd"; exit 1; }
echo "PASS: orient.sh"
