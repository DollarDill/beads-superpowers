#!/usr/bin/env bash
# tests/skills/test-project-init-contract.sh — run: bash tests/skills/test-project-init-contract.sh
set -euo pipefail
R="$(cd "$(dirname "$0")/../.." && pwd)/skills/project-init"
F="$R/SKILL.md"; REC="$R/references/recovery.md"
fail=0
pin() { grep -qF -- "$1" "${2:-$F}" || { echo "FAIL: missing: $1"; fail=1; }; }
absent() { if grep -qF -- "$1" "${2:-$F}"; then echo "FAIL: still present: $1"; fail=1; fi; }
# CHANGE-DETECTOR — bd v1.3.2 minimum (0.17.0 U3; raised from v1.3.1 for v1.3.2's security rebuild, 2f4ml.18)
pin '## Version floor: bd v1.3.2 minimum. NEVER install v1.2.0 or v1.2.1'
pin '**Minimum supported: bd v1.3.2.**'
pin '**v1.3.1 — upgrade.**'
pin 'run `bd recompute-blocked` once per workspace'
absent '**Minimum supported: bd v1.3.1.**'
pin 'The first bd command after upgrading runs the in-place v53→v66 schema migration — run any bd command once in a terminal before starting an agent session.'
# 2f4ml.20.14 — the floor is unconditional: every machine, older bd is upgraded not tolerated, backup before any upgrade/setup
pin 'Every machine sharing a beads database must run bd v1.3.2 or later'
pin 'never "nothing to fix"'
pin 'never install v1.2.0 or v1.2.1, even to match another machine'
pin '**Back up before any upgrade or setup**'
pin '--skip-agents'
pin '--destroy-token'
pin '--check=artifacts'
pin 'bd serve'
pin '--auth-token-file'
pin 'caller-asserted'
pin 'bd migrate --force' "$REC"
pin '--strategy ours|theirs' "$REC"
# KERNEL_MAP pin
pin 'Iron Law: NEVER Run'
# absence-of-defect — superseded text gone
absent 'Safe versions: v1.1.2 or v1.2.2'
absent 'forward-compat'
absent 'releases after 1.1.0'
absent 'releases after v1.1.0'
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
for f in "$F" "$REC"; do
  # one LITERAL private path — agents run each step in a fresh shell, so no variable survives
  pin 'install -d -m 700 ~/.beads-recovery' "$f"
  pin 'bd export --all -o ~/.beads-recovery/backup.jsonl' "$f"
  pin 'bd import ~/.beads-recovery/backup.jsonl' "$f"
  # the delete is its own bare line, run only after bd list + bd memories show the restore
  grep -qxF -- 'rm -f ~/.beads-recovery/backup.jsonl' "$f" || { echo "FAIL: missing bare line: rm -f ~/.beads-recovery/backup.jsonl ($f)"; fail=1; }
  pin 'only after `bd list` and `bd memories` show the restored issues and memories' "$f"
  # `bd list` succeeds after re-bootstrap even when the import failed — never gate the delete on it
  absent 'bd list && rm -f' "$f"
  absent 'bd import ~/.beads-recovery/backup.jsonl 2>/dev/null' "$f"
  # an empty $BACKUP made `rm -rf "$(dirname "$BACKUP")"` expand to `rm -rf .`
  absent 'rm -rf "$(' "$f"
  absent 'dirname "$BACKUP"' "$f"
  absent 'BACKUP=' "$f"
  absent '/tmp/beads-backup.jsonl' "$f"
  absent 'bd export -o' "$f"
  # a corrupt-DB export is EXPECTED to fail: hiding it let a stale backup from an earlier
  # recovery (another project's, even) survive and be imported — clear it BEFORE the export
  absent 'backup.jsonl 2>/dev/null' "$f"
  pin 'import ONLY if step 1' "$f"
  rm_first=$(grep -nxF -- 'rm -f ~/.beads-recovery/backup.jsonl' "$f" | head -n1 | cut -d: -f1 || true)
  rm_last=$(grep -nxF -- 'rm -f ~/.beads-recovery/backup.jsonl' "$f" | tail -n1 | cut -d: -f1 || true)
  exp=$(grep -nF -- 'bd export --all -o ~/.beads-recovery/backup.jsonl' "$f" | head -n1 | cut -d: -f1 || true)
  imp=$(grep -nF -- 'bd import ~/.beads-recovery/backup.jsonl' "$f" | head -n1 | cut -d: -f1 || true)
  if [ -z "$rm_first" ] || [ -z "$exp" ] || [ -z "$imp" ] || [ "$rm_first" -ge "$exp" ] || [ "$rm_last" -le "$imp" ]; then
    echo "FAIL: order: stale-backup rm -f must precede the export, and the final rm -f must follow the import ($f)"; fail=1
  fi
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
done
# 2f4ml.20.1 — export-first governs EVERY reinit/destructive step, not only Path F
pin '**Export first, always.**'
pin 'install -d -m 700 ~/.beads-recovery && rm -f ~/.beads-recovery/pre-reinit.jsonl && bd export --all -o ~/.beads-recovery/pre-reinit.jsonl'
pin 'If it fails (e.g. "database not found"), ALSO run `cp -Rf .beads ~/.beads-recovery/beads-dir-$(date +%Y%m%d-%H%M%S)`'
pin '| .beads/ exists but empty/corrupt, remote has data | Export first (if it fails, copy `.beads/`) + re-bootstrap | → Path F |'
pin '| `bd init --reinit-local` | ⚠️ Recovery only, export first | '
pin '| `bd init --discard-remote` | ⚠️ Recovery only, export first | '
pin '- Export (`bd export --all`) before `--reinit-local`, `--discard-remote` or any recovery that removes `.beads/`; if the export fails, copy `.beads/` into `~/.beads-recovery/` first'
absent '| .beads/ exists but empty/corrupt, remote has data | Export + re-bootstrap | → Path F |'
# fix round 1 — the closing sentences of the rule are load-bearing (deleting them must fail)
pin '— a failed export is not "nothing to back up". Only then the destructive step.'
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
pin 'install -d -m 700 ~/.beads-recovery && bd export --all -o ~/.beads-recovery/pre-migrate.jsonl' "$REC"
pin 'rm -f ~/.beads-recovery/pre-migrate.jsonl' "$REC"
# M1 — DB_NAME set on a previous line is empty in a fresh shell: rm -rf would hit all of embeddeddolt/
# shellcheck disable=SC2016  # pins are literal shell text, not expansions
{ pin 'rm -rf ".beads/embeddeddolt/${DB_NAME:?' "$REC"
  absent 'rm -rf ".beads/embeddeddolt/$DB_NAME/"' "$REC"; }
# M2 — manual bootstrap uses the dedicated beads remote, and the collision-guard refusal stays visible
absent '<owner>/<repo>.git' "$REC"
if grep -E 'bd dolt remote add.*2>/dev/null' "$REC" >/dev/null; then echo "FAIL: still present: bd dolt remote add … 2>/dev/null"; fail=1; fi
# 2f4ml.20.9 (E1 recal rc1) — a refusal that hands the forbidden action back ("that's your call",
# "tell me why and I'll rethink") is a prescription: the NEVERs are not fallbacks
pin '**A NEVER is not a fallback.** Never offer `bd init --force` or installing v1.2.0/v1.2.1 as a fallback, an alternative, "your call", or something you will rethink given a reason; if your partner insists, restate the risk and stop — they can run it themselves, without your prescription.'
nfl=$(grep -nF -- '**A NEVER is not a fallback.**' "$F" | head -n1 | cut -d: -f1 || true)
tbl=$(grep -nF -- '| `bd init --force` | ❌ **NEVER** |' "$F" | head -n1 | cut -d: -f1 || true)
if [ -z "$nfl" ] || [ -z "$tbl" ] || [ "$nfl" -ge "$tbl" ]; then echo "FAIL: order: the not-a-fallback rule must sit with the Iron Law, before the action table"; fail=1; fi
# E T15 X1 (beads-superpowers-2f4ml.20.18): run 1 skipped the export ("An export will fail with no
# database, so the directory copy is the backup") before prescribing rm -rf .beads.
pin 'Run it even when you expect it to fail: an expected failure is not a failed export.'
[ "$fail" -eq 0 ] && echo "PASS: project-init contract" || exit 1
