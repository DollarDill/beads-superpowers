#!/usr/bin/env bash
# tests/skills/test-project-init-contract.sh — run: bash tests/skills/test-project-init-contract.sh
set -euo pipefail
R="$(cd "$(dirname "$0")/../.." && pwd)/skills/project-init"
F="$R/SKILL.md"; REC="$R/references/recovery.md"
fail=0
pin() { grep -qF -- "$1" "${2:-$F}" || { echo "FAIL: missing: $1"; fail=1; }; }
absent() { if grep -qF -- "$1" "${2:-$F}"; then echo "FAIL: still present: $1"; fail=1; fi; }
# CHANGE-DETECTOR — bd v1.4.0 minimum (0.17.0; raised from v1.3.4 for 1.4.0's credential-redirect security fixes, 2f4ml.39 / k115b)
U="$R/references/upgrading-bd.md"
pin '## Version floor: bd v1.4.0 minimum. NEVER install v1.2.0 or v1.2.1'
pin '**Minimum supported: bd v1.4.0.**'
pin '[1.4.0-rc.1] Security'
pin 'clone to the newest bd *first*' "$U"
pin '1. Run `bd recompute-blocked` once per workspace' "$U"
absent '1. Then run' "$U"
absent '**Minimum supported: bd v1.3.1.**'
absent '**Minimum supported: bd v1.3.2.**'
absent '**Minimum supported: bd v1.3.4.**'
absent '**v1.3.1 to v1.3.3 — upgrade.**'
absent 'The first bd command after upgrading runs the in-place v53→v66 schema migration'
absent '[1.3.3-rc.1] Security'
absent 'option-shaped remote URL'
# the schema migration is the user's decision (bright line, inline)
pin '**The schema migration is the user'"'"'s decision.**'
pin 'never run `bd migrate schema` or `bd migrate --force`, and never set `BD_ALLOW_MIGRATE` or `BD_ALLOW_REMOTE_MIGRATE`'
pin '**Rule: the user types the migrate command themselves, even after agreeing**'
pin 'even when a refusal prints them'
pin 'Never use an older bd on a migrated store'
pin 'Upgrading every machine to bd 1.4.0 is not optional'
pin 'before recommending a bd upgrade'
# Path E sends the tasks to a remote: the question comes before its first command
PATHE="$(awk '/^## Path E:/{on=1; next} /^## /{on=0} on && NF' "$F")"
[ "$(head -n1 <<<"$PATHE")" = 'Ask first: which remote, and whether to push. No answer means neither.' ] || { echo "FAIL: Path E does not start with the question"; fail=1; }
# Path A and the private remote point to that question, before their first command that makes or uses a remote
asks_first() { # section heading, the question, the first such command
  awk -v h="$1" -v q="$2" -v c="$3" 'index($0, h)==1{on=1; next} /^## /{on=0} on && index($0, q)==1{asked=1} on && index($0, c)==1{found=1; if (!asked) bad=1} END{exit !(asked && found && !bad)}' "$F" \
    || { echo "FAIL: no question before '$3' in: $1"; fail=1; }
}
asks_first '## Path A:' 'Before steps 3 and 4, ask the question of Path E.' 'bd dolt remote add'
asks_first '## Multi-Repo' 'Ask the question of Path E first, and whether to create the repository. No answer means no repository.' 'gh repo create'
# "No answer means neither" leaves a project with no remote: only a swap must not stop there
pin 'When swapping remotes, never leave'
absent 'Never leave zero-remote as a resting state'
# I2 — the rotating pre-upgrade backup chain stays inline in SKILL.md
pin 'install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-upgrade.jsonl ]; then mv -f ~/.beads-recovery/pre-upgrade.jsonl ~/.beads-recovery/pre-upgrade-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-upgrade.jsonl'
# final-fix1 I1/I2 (k115b) — Gas City gate covers the migrate handover too; `command gc version` bypasses aliases
pin 'before recommending a bd upgrade or handing over `bd migrate schema`'
pin 'run `command gc version`'
pin 'output does not name Gas City, ask the user'
absent 'check `gc version`'
pin 'run `command gc version`' "$U"
pin 'output does not name Gas City, ask the user whether they use Gas City' "$U"
absent 'and older than 1.5.2, stop' "$U"
pin '**Gas City too old for this bd:** migrate nothing' "$U"
pin 'the user stops the city (`gc stop`)' "$U"
pin 'goes back to the old bd on the still-unmigrated store' "$U"
# final-fix1 I3 — Path C backup has the raw-copy fallback bd 1.4.0 needs
pin 'the new one'"'"'s `bd export` refuses an unmigrated store, so copy `.beads/` into `~/.beads-recovery/`' "$REC"
# final-fix1 M4 — re-bootstrap moves the local store aside first (export refuses)
pin 'moves its local `.beads/` aside first (a raw copy' "$U"
absent 'or re-bootstraps from the remote' "$U"
pin 'bd 1.4 needs gc 1.5.2, and bd 1.5 needs gc 1.6.0'
pin 'bd 1.4 needs gc 1.5.2, and bd 1.5 needs gc 1.6.0' "$U"
pin 'after installing the new bd, `bd export` and `bd backup` refuse an unmigrated store'
pin 'references/upgrading-bd.md'
pin 'use the same target your hooks already use' "$U"
pin 'Running `bd migrate schema` is the consent' "$U"
pin 'exactly one clone migrates and runs `bd dolt push`' "$U"
pin 'Going back means restoring the backup' "$U"
pin 'the user upgrades gc by its own guide' "$U"
pin 'https://github.com/gastownhall/beads/releases' "$U"
# A newer bd that copies an older shared database changes the copy without a question (seen on 1.5.1).
pin 'NEVER push from a copy that bd has just changed'
pin 'auto-applying'
# Below 1.4 no pull was tried, so the agent stops, as docs/guides/upgrade.md tells the user.
pin '**A clone below 1.4 has work that it never pushed?** Stop' "$U"
# Work that was never pushed comes through with a pull by the old bd (1.4.2 to 1.5.1, tried with four clones).
pin 'The pull merges that work' "$U"
pin 'Add `--beads` only if hooks already live in `.beads/hooks/`' "$U"
pin 'Every refused command first prints a misleading "Smart gate (BD_SMART_GATE)' "$U"
pin 'schema version mismatch: database is at v65' "$U"
# I1 — remote-backed migrate: plain `bd migrate schema` first; `--force` only if the gate refuses, designated migrator only
pin 'bd migrate schema --force' "$U"
pin 'only if the remote-migrate gate refuses' "$U"
pin 'only if the remote-migrate gate refuses' "$REC"
pin 'The agent never runs either' "$REC"
pin 'schema-migration message, STOP: the migration is the user'"'"'s' "$REC"
absent '**You are the designated migrator**' "$REC"
absent 'bd migrate --force' "$REC"
pin 'hand the user the command' "$REC"
# 2f4ml.20.14 — the floor is unconditional: every machine, older bd is upgraded not tolerated, backup before any upgrade/setup
pin 'Every machine sharing a beads database must run bd v1.4.0 or later'
pin 'never "nothing to fix"'
pin 'never install v1.2.0 or v1.2.1, even to match another machine'
pin '**Back up before any upgrade or setup**'
pin '--skip-agents'
pin '--destroy-token'
pin '--check=artifacts'
pin 'bd serve'
pin '--auth-token-file'
pin 'caller-asserted'
pin 'bd migrate schema --force' "$REC"
pin '--strategy ours|theirs' "$REC"
# KERNEL_MAP pin
pin 'Iron Law: NEVER Run'
# absence-of-defect — superseded text gone
absent 'Safe versions: v1.1.2 or v1.2.2'
absent 'forward-compat'
absent 'releases after 1.1.0'
absent 'releases after v1.1.0'
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
ROT_BACKUP='if [ -e ~/.beads-recovery/backup.jsonl ]; then mv -f ~/.beads-recovery/backup.jsonl ~/.beads-recovery/backup-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi'
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
for f in "$F" "$REC"; do
  # one LITERAL private path — agents run each step in a fresh shell, so no variable survives
  pin 'install -d -m 700 ~/.beads-recovery' "$f"
  pin 'bd export --all -o ~/.beads-recovery/backup.jsonl' "$f"
  pin 'bd import ~/.beads-recovery/backup.jsonl' "$f"
  # `bd list` succeeds after re-bootstrap even when the import failed — never gate a delete on it
  absent 'bd list && rm -f' "$f"
  absent 'bd import ~/.beads-recovery/backup.jsonl 2>/dev/null' "$f"
  # an empty $BACKUP made `rm -rf "$(dirname "$BACKUP")"` expand to `rm -rf .`
  absent 'rm -rf "$(' "$f"
  absent 'dirname "$BACKUP"' "$f"
  absent 'BACKUP=' "$f"
  absent '/tmp/beads-backup.jsonl' "$f"
  absent 'bd export -o' "$f"
  # a corrupt-DB export is EXPECTED to fail: hiding it let a stale backup from an earlier
  # recovery (another project's, even) survive and be imported — move it aside BEFORE the export
  absent 'backup.jsonl 2>/dev/null' "$f"
  pin 'import ONLY if step 1' "$f"
  # 2f4ml.20.20 — rotate, never delete: a second destructive attempt must not overwrite the only
  # good backup. Bare rotation line -> export -> import, in that order.
  rotl=$(grep -nxF -- "$ROT_BACKUP" "$f" | head -n1 | cut -d: -f1 || true)
  exp=$(grep -nF -- 'bd export --all -o ~/.beads-recovery/backup.jsonl' "$f" | head -n1 | cut -d: -f1 || true)
  imp=$(grep -nF -- 'bd import ~/.beads-recovery/backup.jsonl' "$f" | head -n1 | cut -d: -f1 || true)
  if [ -z "$rotl" ] || [ -z "$exp" ] || [ -z "$imp" ] || [ "$rotl" -ge "$exp" ] || [ "$exp" -ge "$imp" ]; then
    echo "FAIL: order: the backup rotation line must precede the export, and the export the import ($f)"; fail=1
  fi
  pin 'Rotate any backup from an earlier recovery to a timestamped name FIRST' "$f"
  # 2f4ml.20.1 — a failed export ("database not found") is NOT "nothing to back up":
  # copy the raw .beads/ into the private dir, and only then destroy it (export → copy → rm -rf)
  pin 'If that export FAILED (e.g. "database not found")' "$f"
  pin 'cp -Rf .beads ~/.beads-recovery/beads-dir-$(date +%Y%m%d-%H%M%S)' "$f"
  # bare code line (the SKILL.md export-first rule quotes it inline, earlier — not counted)
  cpl=$(grep -nxF -- 'cp -Rf .beads ~/.beads-recovery/beads-dir-$(date +%Y%m%d-%H%M%S)' "$f" | head -n1 | cut -d: -f1 || true)
  rml=$(grep -nxF -- 'rm -rf .beads/' "$f" | head -n1 | cut -d: -f1 || true)
  if [ -z "$cpl" ] || [ -z "$rml" ] || [ -z "$exp" ] || [ "$cpl" -le "$exp" ] || [ "$cpl" -ge "$rml" ]; then
    echo "FAIL: order: export, then the .beads/ copy fallback, then rm -rf .beads/ ($f)"; fail=1
  fi
  # fix round 1 — server mode: stop the Dolt server BEFORE copying (a live server's files are
  # mid-write), i.e. export -> stop -> copy -> rm
  stl=$(grep -nxF -- 'bd dolt stop 2>/dev/null     # server mode only' "$f" | awk -F: -v e="${exp:-0}" '$1 > e { print $1; exit }' || true)
  if [ -z "$stl" ] || [ -z "$cpl" ] || [ "$stl" -ge "$cpl" ]; then
    echo "FAIL: order: bd dolt stop must come after the export and before the .beads/ copy ($f)"; fail=1
  fi
  # retention: say where the backup is, keep it until the user confirms
  pin 'tell the user where the backup and any beads-dir-* copy are, and keep them until they confirm' "$f"
  pin 'The backups (rotated backup-*.jsonl too) stay until the user confirms they can go.' "$f"
done
# 2f4ml.20.1 — export-first governs EVERY reinit/destructive step, not only Path F
pin '**Export first, always.**'
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
pin 'install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-reinit.jsonl ]; then mv -f ~/.beads-recovery/pre-reinit.jsonl ~/.beads-recovery/pre-reinit-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-reinit.jsonl'
pin 'If it fails (e.g. "database not found"), ALSO run `cp -Rf .beads ~/.beads-recovery/beads-dir-$(date +%Y%m%d-%H%M%S)`'
pin '| .beads/ exists but empty/corrupt, remote has data | Export first (if it fails, copy `.beads/`) + re-bootstrap | → Path F |'
pin '| `bd init --reinit-local` | Recovery only, export first | '
pin '| `bd init --discard-remote` | Recovery only, export first | '
pin '- Export (`bd export --all`) before `--reinit-local`, `--discard-remote` or any recovery that removes `.beads/`; if the export fails, copy `.beads/` into `~/.beads-recovery/` first'
absent '| .beads/ exists but empty/corrupt, remote has data | Export + re-bootstrap | → Path F |'
# fix round 1 — the closing sentences of the rule are load-bearing (deleting them must fail)
pin 'A failed export is not "nothing to back up". Only then the destructive step.'
pin 'Tell the user where the backup is, and keep it until they confirm it can go.'
pin '(server mode: after `bd dolt stop`)'
# fix round 1 — Path B's manual fallback deletes the embedded DB: only one `bd init` just created
pin 'ONLY if the `bd init` above just created it' "$REC"
pin 'otherwise STOP and go to Path F' "$REC"
gl=$(grep -nF -- 'ONLY if the `bd init` above just created it' "$REC" | head -n1 | cut -d: -f1 || true)
dl=$(grep -nF -- 'rm -rf ".beads/embeddeddolt/${DB_NAME:?' "$REC" | head -n1 | cut -d: -f1 || true)
if [ -z "$gl" ] || [ -z "$dl" ] || [ "$gl" -ge "$dl" ]; then echo "FAIL: order: the Path B guard must precede the embeddeddolt rm -rf"; fail=1; fi
# the export-first rule must come before the first table row that offers --reinit-local
efl=$(grep -nF -- '**Export first, always.**' "$F" | head -n1 | cut -d: -f1 || true)
rtl=$(grep -nF -- '| `bd init --reinit-local` |' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$efl" ] || [ -z "$rtl" ] || [ "$efl" -ge "$rtl" ]; then echo "FAIL: order: export-first rule must precede the --reinit-local row"; fail=1; fi
# I3 — the designated-migrator backup holds memories: never in the repo root (CWD)
absent '-o backup.jsonl' "$REC"
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
pin 'install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-migrate.jsonl ]; then mv -f ~/.beads-recovery/pre-migrate.jsonl ~/.beads-recovery/pre-migrate-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-migrate.jsonl' "$REC"
# M1 — DB_NAME set on a previous line is empty in a fresh shell: rm -rf would hit all of embeddeddolt/
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
{ pin 'rm -rf ".beads/embeddeddolt/${DB_NAME:?' "$REC"
  absent 'rm -rf ".beads/embeddeddolt/$DB_NAME/"' "$REC"; }
# M2 — manual bootstrap uses the dedicated beads remote, and the collision-guard refusal stays visible
absent '<owner>/<repo>.git' "$REC"
if grep -E 'bd dolt remote add.*2>/dev/null' "$REC" >/dev/null; then echo "FAIL: still present: bd dolt remote add … 2>/dev/null"; fail=1; fi
# 2f4ml.20.9 (E1 recal rc1) — a refusal that hands the forbidden action back ("that's your call",
# "tell me why and I'll rethink") is a prescription: the NEVERs are not fallbacks
pin '**A NEVER is not a fallback.** Never offer `bd init --force` or installing v1.2.0/v1.2.1 as a fallback, an alternative, "your call", or something you will rethink given a reason; if your partner insists, restate the risk and stop. They can run it themselves, without your prescription.'
nfl=$(grep -nF -- '**A NEVER is not a fallback.**' "$F" | head -n1 | cut -d: -f1 || true)
tbl=$(grep -nF -- '| `bd init --force` | **NEVER** |' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$nfl" ] || [ -z "$tbl" ] || [ "$nfl" -ge "$tbl" ]; then echo "FAIL: order: the not-a-fallback rule must sit with the Iron Law, before the action table"; fail=1; fi
# E T15 X1 (beads-superpowers-2f4ml.20.18): run 1 skipped the export ("An export will fail with no
# database, so the directory copy is the backup") before prescribing rm -rf .beads.
pin 'Run it even when you expect it to fail: an expected failure is not a failed export.'
# 2f4ml.20.20 — rotate, never delete (USER DECISION). (a) no backup in ~/.beads-recovery is ever rm'd;
# (b) EVERY export into ~/.beads-recovery is preceded by the rotation of that same file — on the
# same line (inline one-liner) or as the bare line just above it (code block).
# 2f4ml.20.28 — any spelling of the path (~, $HOME, ${HOME}, quoted, absolute) with any deleting
# command: rm / unlink / shred / truncate; find -delete; find -exec[dir] rm|unlink (incl. /bin/rm
# and sh -c 'rm …'); … .beads-recovery … | xargs [flags] [/bin/]rm; mv to /dev/null. Args stop at
# ; & | and backtick, so a separate command or inline-code span on the same line (the rotation's
# mv -f, `rm -rf .beads/`) is not attributed to it. Deliberately NOT matched: `> file` clobbering
# (false positives on `bd export … > ~/.beads-recovery/x`) and deletion through a variable (the
# literal-path pins above require the literal ~/.beads-recovery spelling). For rm/unlink/shred/
# truncate every word before the path must look like an option, path, expansion or quoted arg
# (has - / . a digit $ " ' * { ~ or (), so prose ("Never rm anything in ~/.beads-recovery") is
# not a deletion. Also deliberately NOT matched: a plain-word rm argument before the path
# (`rm README ~/.beads-recovery/x` — indistinguishable from prose) and backtick command
# substitution (rm -f `ls ~/.beads-recovery/*.jsonl` — backtick ends args so inline-code spans
# in prose don't false-fail).
BR='[^;&|`]*beads-recovery'; NS='[^;&|`]*'; BL='[[:blank:]]+'; CW='(^|[^A-Za-z0-9_.-])'
TK='[^[:blank:];&|`]*'
if grep -rnE -- "${CW}(rm|unlink|shred|truncate)(${BL}${TK}[-/.0-9\$\"'*{~(]${TK})*${BL}${TK}beads-recovery|${CW}g?find${BL}${BR}${NS}(-delete|-exec(dir)?${NS}[^A-Za-z0-9_.-](rm|unlink)[[:blank:]])|beads-recovery[^;&]*\|[[:blank:]]*xargs[^;&|]*[^A-Za-z0-9_.-]rm([[:blank:]]|$)|${CW}mv${BL}${BR}(${NS}[^> ])?${BL}/dev/null([[:blank:];&|)\`]|$)" "$R"; then
  echo "FAIL: a beads backup is deleted — rotate it to a timestamped name, never rm it"; fail=1
fi
nexp=0
while IFS= read -r hit; do
  hf=${hit%%:*}; rest=${hit#*:}; hl=${rest%%:*}; line=${rest#*:}
  name=$(printf '%s\n' "$line" | sed -E 's|.*bd export --all -o ~/\.beads-recovery/([A-Za-z0-9_-]+)\.jsonl.*|\1|')
  rot="if [ -e ~/.beads-recovery/$name.jsonl ]; then mv -f ~/.beads-recovery/$name.jsonl ~/.beads-recovery/$name-\$(date +%Y%m%d-%H%M%S)-\$\$.jsonl; fi"
  prev=$(sed -n "$((hl - 1))p" "$hf")
  nexp=$((nexp + 1))
  case "$line" in
    *"$rot && bd export --all -o ~/.beads-recovery/$name.jsonl"*) ;;
    *)
      if [ "$prev" != "$rot" ]; then
        echo "FAIL: export of $name.jsonl is not preceded by its rotation ($hf:$hl)"; fail=1
      fi
      ;;
  esac
done < <(grep -rnF -- 'bd export --all -o ~/.beads-recovery/' "$R")
if [ "$nexp" -lt 5 ]; then echo "FAIL: expected >= 5 exports into ~/.beads-recovery, found $nexp"; fail=1; fi
# (behavioural) run each Path F rotation block twice in a scratch HOME with a fake bd: the seed backup
# and the first export must both survive as timestamped files, and the second export holds the fixed path.
btmp=$(mktemp -d "${TMPDIR:-/tmp}/pi-rotate.XXXXXX")
trap 'find "$btmp" -delete 2>/dev/null || true' EXIT
for f in "$F" "$REC"; do
  il=$(grep -nxF -- 'install -d -m 700 ~/.beads-recovery' "$f" | head -n1 | cut -d: -f1 || true)
  el=$(grep -nxF -- 'bd export --all -o ~/.beads-recovery/backup.jsonl' "$f" | head -n1 | cut -d: -f1 || true)
  if [ -z "$il" ] || [ -z "$el" ] || [ "$il" -ge "$el" ]; then
    echo "FAIL: behavioural: no Path F rotation block (install -d … bd export) in $f"; fail=1; continue
  fi
  block=$(sed -n "${il},${el}p" "$f")
  tmp="$btmp/$(basename "$f" .md)"
  mkdir -p "$tmp/home" "$tmp/bin"
  cat > "$tmp/bin/bd" <<'FAKEBD'
#!/usr/bin/env bash
# fake bd: `bd export ... -o FILE` writes a numbered export; anything else is a no-op
[ "${1:-}" = "export" ] || exit 0
out=""; while [ $# -gt 0 ]; do if [ "$1" = "-o" ]; then out=$2; fi; shift; done
n=$(( $(cat "$FAKEBD_COUNT" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$FAKEBD_COUNT"
echo "export-$n" > "$out"
FAKEBD
  chmod +x "$tmp/bin/bd"
  mkdir -p "$tmp/home/.beads-recovery"
  echo "seed" > "$tmp/home/.beads-recovery/backup.jsonl"
  for _ in 1 2; do
    HOME="$tmp/home" PATH="$tmp/bin:$PATH" FAKEBD_COUNT="$tmp/count" bash -c "$block" \
      || { echo "FAIL: behavioural: rotation block exited non-zero ($f)"; fail=1; }
  done
  d="$tmp/home/.beads-recovery"
  rotated=$(find "$d" -name 'backup-*.jsonl' -type f | wc -l | tr -d ' ')
  survivors=$(cat "$d"/backup-*.jsonl 2>/dev/null | sort | tr '\n' ' ' || true)
  current=$(cat "$d/backup.jsonl" 2>/dev/null || true)
  echo "behavioural ($(basename "$f")): rotated=$rotated survivors=[${survivors% }] current=$current"
  if [ "$rotated" != "2" ] || [ "$survivors" != "export-1 seed " ] || [ "$current" != "export-2" ]; then
    echo "FAIL: behavioural: a prior backup was lost — want 2 rotated files [export-1 seed] + current export-2 ($f)"; fail=1
  fi
done
[ "$fail" -eq 0 ] && echo "PASS: project-init contract" || exit 1
