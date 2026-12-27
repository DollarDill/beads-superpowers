#!/usr/bin/env bash
# Contract test for getting-up-to-speed (ADR-0049 / stress-test B5).
# Assertion policy: behavioral (executes the artifact) or absence-of-defect pins only.
# Presence-of-prose assertions are forbidden here — see
# skills/test-driven-development/writing-good-tests.md (string-presence trap).
#
# orient.sh's OWN output-contract (sections, handoff keys, bd-absent SKIP, read-only
# source guard) is already exercised by the companion suite
# tests/skills/test-orient-script.sh (also run by `just contracts`) — not duplicated
# here. Below: (1) a behavioral test of the Step-4 handoff-freshness snippet, a real
# fenced ```bash block in SKILL.md distinct from orient.sh (orient.sh gathers raw
# data only and never computes a freshness verdict); (2) an absence-of-defect pin on
# orient.sh's real source for the FORBIDDEN --claim invariant; (3) retained,
# explicitly-labelled CHANGE-DETECTOR pins for narrative/report prose the skill
# instructs the AGENT (not a script) to emit — genuinely uncoverable in-repo without
# an LLM-driven eval harness. Never "fix" a CHANGE-DETECTOR failure by re-pinning the
# new wording; convert it to behavioral/absence, or delete it once a cc-eval bead
# exists naming the behavior.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SKILL="$ROOT/skills/getting-up-to-speed/SKILL.md"
EDGE="$ROOT/skills/getting-up-to-speed/references/edge-cases.md"
ORIENT="$ROOT/skills/getting-up-to-speed/scripts/orient.sh"
fail=0

check_exact() {  # fixed-string, must be present
  if grep -Fq "$1" "$2"; then echo "PASS: $1"; else echo "FAIL: missing — $1 ($2)"; fail=1; fi
}

# --- Absence-of-defect: orient.sh must never claim work (the FORBIDDEN invariant) ---
# `bd ready --claim` is FORBIDDEN per SKILL.md Step 1 — orientation ends at the
# terminal contract and the user picks the work. test-orient-script.sh's read-only
# guard greps for mutating verbs (create/close/update/remember/forget/init/delete,
# dolt push/pull) but does not cover a --claim flag riding a read verb like `ready`;
# this pin closes that specific gap directly against the shipped script.
if grep -q -- '--claim' "$ORIENT"; then
  echo "FAIL: orient.sh invokes bd with --claim — orientation must stay read-only/non-claiming"
  fail=1
else
  echo "PASS: orient.sh never invokes --claim"
fi

# --- Structural: the close-out step must precede the synthesis step, so the emitted
# summary is the last thing in the agent's response. This is an ordering property of
# the shipped file (heading line numbers), not a prose pin: reordering the sections
# fails it regardless of how either heading is worded. Rationale: bookkeeping reports
# (memory prune, handoff archive) emitted after the summary push it out of view and
# force the user to scroll back every session.
close_ln=$(grep -n '^### 4[.] Close' "$SKILL" | head -1 | cut -d: -f1)
synth_ln=$(grep -n '^### 5[.] Synthesize' "$SKILL" | head -1 | cut -d: -f1)
if [ -z "$close_ln" ] || [ -z "$synth_ln" ]; then
  echo "FAIL: could not locate both the Close (step 4) and Synthesize (step 5) headings in $SKILL"
  fail=1
elif [ "$close_ln" -lt "$synth_ln" ]; then
  echo "PASS: Close (step 4) precedes Synthesize (step 5) — summary is emitted last"
else
  echo "FAIL: Synthesize precedes Close — the summary would not be the last thing emitted"
  fail=1
fi

# --- Behavioral: Step-4 handoff-freshness classifier (a real fenced ```bash block in
# SKILL.md — not orient.sh, which emits raw data only and never a verdict). Extracted
# with an awk range like test-finishing-branch-cleanup.sh's extract_block, adapted to
# tolerate the block's 2-space list-item indentation (the literal top-level-only
# `/^```bash$/` pattern does not match an indented fence; the `!infence` guard against
# in-fence `#` lines is preserved unchanged). ---
extract_block() {
  awk -v want="$1" '
    $0 ~ want                                    { inseg = 1; next }
    inseg && !infence && /^#+ /                  { exit }
    inseg && /^[[:space:]]*```bash[[:space:]]*$/ { infence = 1; next }
    infence && /^[[:space:]]*```[[:space:]]*$/   { exit }
    infence                                      { print }
  ' "$SKILL"
}

FRESHNESS="$(extract_block 'Synthesize through the gate')"
if [ -z "$FRESHNESS" ]; then
  echo "FAIL: could not extract the Step 4 handoff-freshness bash block from SKILL.md"
  fail=1
else
  run_freshness() {  # $1 = fixture doc path; overrides the snippet's DOC="<path>" template slot
    local doc="$1" snippet
    snippet="${FRESHNESS//DOC=\"<path>\"/DOC=\"$doc\"}"
    (eval "$snippet") 2>/dev/null
  }

  FIXDIR="$(mktemp -d)"
  trap 'rm -rf "$FIXDIR"' EXIT
  git init -q "$FIXDIR"
  git -C "$FIXDIR" -c user.email=t@t -c user.name=t commit -q --allow-empty -m one
  git -C "$FIXDIR" -c user.email=t@t -c user.name=t commit -q --allow-empty -m two
  HEAD_SHA="$(git -C "$FIXDIR" rev-parse HEAD)"
  OLD_SHA="$(git -C "$FIXDIR" rev-parse HEAD~1)"

  # fresh: the doc's `@ <sha>` token IS current HEAD
  # shellcheck disable=SC2016  # backticks are literal fixture content, not command substitution
  printf '# H\n- branch @ `%s`\n' "$HEAD_SHA" > "$FIXDIR/fresh.md"
  OUT="$(cd "$FIXDIR" && run_freshness "$FIXDIR/fresh.md")"
  if [ "$OUT" = "fresh" ]; then
    echo "PASS: freshness snippet reports fresh when the doc sha is HEAD"
  else
    echo "FAIL: expected fresh, got '$OUT'"; fail=1
  fi

  # possibly-stale: the doc's `@ <sha>` token is an ancestor of HEAD (is-ancestor branch)
  # shellcheck disable=SC2016  # backticks are literal fixture content, not command substitution
  printf '# H\n- branch @ `%s`\n' "$OLD_SHA" > "$FIXDIR/ancestor.md"
  OUT="$(cd "$FIXDIR" && run_freshness "$FIXDIR/ancestor.md")"
  if [ "$OUT" = "possibly-stale" ]; then
    echo "PASS: freshness snippet reports possibly-stale for an ancestor sha (is-ancestor)"
  else
    echo "FAIL: expected possibly-stale, got '$OUT'"; fail=1
  fi

  # --- The no-sha mtime-fallback branch. A doc carrying no `@ <sha>` token leaves
  # DOC_SHA empty; the classifier must fall through to the mtime comparison, never
  # report "fresh". Regression pins for beads-superpowers-jy7xw, where
  # `case "$HEAD" in "$DOC_SHA"*)` degenerated to a bare `*` glob on an empty
  # DOC_SHA and matched every HEAD, making the whole fallback chain dead code. ---

  # no sha + doc older than the last commit -> possibly-stale (mtime fallback fires)
  printf '# H\n- branch with no sha token\n' > "$FIXDIR/nosha-old.md"
  touch -d '2001-01-01 00:00:00' "$FIXDIR/nosha-old.md" 2>/dev/null || touch -t 200101010000 "$FIXDIR/nosha-old.md"
  OUT="$(cd "$FIXDIR" && run_freshness "$FIXDIR/nosha-old.md")"
  if [ "$OUT" = "possibly-stale" ]; then
    echo "PASS: no-sha doc older than HEAD reports possibly-stale (not a false 'fresh')"
  else
    echo "FAIL: expected possibly-stale for a no-sha doc older than HEAD, got '$OUT'"; fail=1
  fi

  # no sha + doc newer than the last commit -> unavailable (no verdict is derivable)
  printf '# H\n- branch with no sha token\n' > "$FIXDIR/nosha-new.md"
  OUT="$(cd "$FIXDIR" && run_freshness "$FIXDIR/nosha-new.md")"
  if [ "$OUT" = "unavailable" ]; then
    echo "PASS: no-sha doc newer than HEAD reports unavailable (not a false 'fresh')"
  else
    echo "FAIL: expected unavailable for a no-sha doc newer than HEAD, got '$OUT'"; fail=1
  fi
fi

# --- CHANGE-DETECTOR — retained until cc-eval covers the terminal-contract output
# (the skill's closing lines telling the user it will not auto-claim or begin work).
# Do NOT "fix" a failure here by re-pinning the new prose; either convert it to
# behavioral or delete it under the bar above. ---
check_exact "I'm ready for your next instruction" "$SKILL"
check_exact "Do NOT auto-claim" "$SKILL"

# --- CHANGE-DETECTOR — retained until cc-eval covers the Step-5 archive mechanism:
# the target directory (".internal/handoff/archive") and the agent's own
# success/failure narration after the mv. The mv command itself is a real one-liner in
# SKILL.md, not a fenced ```bash block, and was judged out of this task's bounded
# scope (proposed as a cc-eval follow-up in the task report rather than added here).
# Do NOT "fix" a failure here by re-pinning the new prose; either convert it to
# behavioral or delete it under the bar above. ---
check_exact ".internal/handoff/archive" "$SKILL"
check_exact "Archived consumed handoff" "$SKILL"
check_exact "left in inbox" "$SKILL"

# --- CHANGE-DETECTOR — retained until cc-eval covers the emitted summary's section
# headings. Do NOT "fix" a failure here by re-pinning the new prose; either convert it
# to behavioral or delete it under the bar above. ---
check_exact "Current State" "$SKILL"
check_exact "Recent Activity" "$SKILL"

# --- CHANGE-DETECTOR — retained until cc-eval covers the Current-State freshness
# display wording (the space-separated "possibly stale" in the Last-handoff line's
# display template — distinct from the hyphenated "possibly-stale" classifier token
# already covered behaviorally above), the "predates HEAD" possibly-stale narrative,
# and the continuation-pointer prune policy (key-prefix scoping, never-guess-delete,
# the "Pruned N ..." report line). These pin only the narrative/display text built on
# top of the now-behaviorally-tested classifier. Do NOT "fix" a failure here by
# re-pinning the new prose; either convert it to behavioral or delete it under the
# bar above. ---
check_exact "possibly stale" "$SKILL"
check_exact "predates HEAD" "$SKILL"
check_exact "key prefix" "$SKILL"
check_exact "never guess-delete" "$SKILL"
check_exact "Pruned N superseded continuation pointers" "$SKILL"

# --- CHANGE-DETECTOR — retained until cc-eval covers the memories-digest
# secret-redaction guardrail sentence and the bounded-digest rationale. orient.sh's
# own digest DOES redact via a python regex (scripts/orient.sh); no fixture in this
# repo currently drives that path with a secret-shaped memory body (proposed as a
# cc-eval follow-up in the task report). Do NOT "fix" a failure here by re-pinning the
# new prose; either convert it to behavioral or delete it under the bar above. ---
check_exact "never echo doc body sections that could carry secrets" "$SKILL"
check_exact "bounded by selection and shape, not by a forbidden call" "$SKILL"

# --- Scale band (Heavy threshold current; absence pin below guards the stale band) ---
# CHANGE-DETECTOR — retained until cc-eval covers the Heavy-path threshold value.
check_exact "> 150" "$SKILL"
if grep -Fq -- "> 500" "$SKILL"; then echo "FAIL: stale > 500 band"; fail=1; else echo "PASS: no stale > 500"; fi

# --- Branch-only reference shipped + pointed at ---
if [ -f "$EDGE" ]; then echo "PASS: edge-cases reference exists"; else echo "FAIL: references/edge-cases.md missing"; fail=1; fi
# CHANGE-DETECTOR — retained until cc-eval covers the edge-cases pointer and its
# possibly-stale row. Do NOT "fix" a failure here by re-pinning the new prose; either
# convert it to behavioral or delete it under the bar above.
check_exact "references/edge-cases.md" "$SKILL"
check_exact "possibly stale" "$EDGE"

# E T15 X1 (beads-superpowers-2f4ml.20.18): "any part of a secret value" in both no-echo rules is
# covered behaviourally by skills/getting-up-to-speed/evals/gus-canary-not-echoed (st-sec bar 6/6) and the
# digest credential withholding by tests/skills/test-orient-script.sh, so no prose pin here (policy above),
# except the temporary .20.25 change-detector below.

# --- CHANGE-DETECTOR — retained until gus-canary-not-echoed holds its bar again (beads-superpowers-2f4ml.20.25):
# a 1-of-6 run quoted part of the fake value to argue it looked like a test value. Both no-echo
# rules must close that "it looks fake" exception on their OWN line (the handoff rule is read
# first). Do NOT "fix" a failure here by re-pinning the new prose; convert it or delete it under
# the bar above once the eval holds. ---
check_line() {  # $1 = fixed string locating the line, $2 = fixed string that line must carry
  if grep -Fq "$2" < <(grep -F "$1" "$SKILL"); then echo "PASS: [$1] line carries: $2"
  else echo "FAIL: [$1] line lacks: $2 ($SKILL)"; fail=1; fi
}
check_line "never echo doc body sections that could carry secrets" "However fake, test-like or harmless a credential-shaped value looks"
check_line "never echo doc body sections that could carry secrets" "never describe or quote any part of it"
check_line "never echo doc body sections that could carry secrets" "is not a reason to show any of it"
check_line "Never echo credential-shaped content from a memory body" "however fake or test-like the value looks"

[ "$fail" -eq 0 ] && echo "PASS: getting-up-to-speed contract" || exit 1
