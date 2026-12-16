#!/usr/bin/env bash
# diagnose.sh — project-init read-only diagnostic battery. RAW DATA ONLY: no verdicts, no fixes.
# The diagnosis->path decision is authored by the agent from this output (never automated here).
set -uo pipefail

# Bounded, non-fatal runner. Captures "$@"'s own exit status via the assignment
# (not the trailing `| head`, whose own zero exit would otherwise mask a failure
# under `pipefail` — see tests/skills/test-diagnose-script.sh for the contract).
b() {
  local out
  out=$("$@" 2>/dev/null) || return 1
  printf '%s\n' "$out" | head -10
}

echo "== versions =="
b bd version   || echo "bd: UNAVAILABLE (install: https://github.com/gastownhall/beads)"
b dolt version || echo "dolt: UNAVAILABLE (embedded mode needs no separate dolt binary)"

echo "== beads-dir =="
if [ -d .beads ]; then b ls -la .beads/; else echo ".beads/: ABSENT"; fi

echo "== config =="
b cat .beads/config.yaml   || echo "config.yaml: UNAVAILABLE"
b cat .beads/metadata.json || echo "metadata.json: UNAVAILABLE"

echo "== db =="
b bd list -n 5 || echo "bd list: UNAVAILABLE (db unreadable or absent)"
b bd vc status || echo "bd vc status: UNAVAILABLE"

echo "== dolt-remote =="
b bd dolt remote list || echo "bd dolt remote: UNAVAILABLE"
CFG_REMOTE=$(sed -n 's/^[[:space:]]*sync.remote:[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' .beads/config.yaml 2>/dev/null | head -1)
if [ -n "$CFG_REMOTE" ]; then
  git ls-remote "$CFG_REMOTE" 2>/dev/null | grep -i dolt | head -3 || echo "configured beads remote: unreachable or no dolt refs"
else
  echo "configured beads remote: NONE (sync.remote unset)"
fi
# Heredoc, not a pipe (pipefail grep -q race, SC2337) and not `< <(...)` (rejected by sh).
if grep -qi dolt <<EOF
$(git ls-remote origin 2>/dev/null)
EOF
then
  echo "WARNING: dolt refs on git origin (code repo) - beads data belongs on the dedicated beads remote (ADR-0057)"
else
  echo "git origin: clean (no dolt refs)"
fi

echo "== gitignore =="
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git -C "$(git rev-parse --show-toplevel)" check-ignore -q .beads.gate.lock 2>/dev/null; then
    echo "gitignore: gate.lock ignored"
  else
    echo "WARNING: *.gate.lock* is not gitignored - bd 1.3.x drops .beads.gate.lock at the repo root; add '*.gate.lock*' to .gitignore (bd doctor cannot add it in embedded mode)"
  fi
else
  echo "gitignore: SKIP (not a git repo)"
fi

exit 0
