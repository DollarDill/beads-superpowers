#!/usr/bin/env bash
# selftest.sh — guard-the-guards: mutations that MUST make the suite fail.
# A checker that cannot fail is decoration.
# Mutations 1, 2 and 4 were retired with the scripted installer (0.17.0); numbering is kept so commit messages citing later mutations stay valid.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
rc=0
expect_red() {  # expect_red <label> <cmd>...
  local label="$1"; shift
  if "$@" > /dev/null 2>&1; then
    echo "SELFTEST FAIL: '$label' should have gone RED but passed"; rc=1
  else
    echo "SELFTEST ok: '$label' correctly fails"
  fi
}
expect_green() {  # expect_green <label> <cmd>... — the GREEN-control counterpart to expect_red.
  local label="$1"; shift
  if "$@" > /dev/null 2>&1; then
    echo "SELFTEST ok: '$label' correctly passes"
  else
    echo "SELFTEST FAIL: '$label' should have gone GREEN but failed"; rc=1
  fi
}

# Mutation 3: corrupted manifest JSON -> manifest assertion fails.
MUT3=$(mktemp -d)
echo '{ not json' > "$MUT3/plugin.json"
expect_red "corrupt manifest" python3 -c "import json; json.load(open('$MUT3/plugin.json'))"
rm -rf "$MUT3"

# Mutations 5-7: check-kb-labels.sh (the KB label guard) actually fails on each
# of its 3 invariants. Each mutation creates its violation bead in a THROWAWAY
# scratch bd DB (mktemp -d OUTSIDE the repo tree, `bd init` there) — NEVER the
# real, Dolt-synced store. The idiom needs no db-flag plumbing: the guard
# resolves its vocab file from $0 (this repo's scripts/ dir, always an
# absolute path here), while `bd list` auto-discovers whatever .beads is
# above the CALLER's CWD. Running the guard with CWD = the scratch dir (via
# `bash -c "cd '$SBx' && bash '$REPO_ROOT/scripts/check-kb-labels.sh'"`) makes
# it see ONLY the scratch DB. After each mutation we assert THIS mutation's
# scratch bead id is absent from the real store — keyed on the specific id,
# NOT global emptiness, so it stays green after T4 migrates real kb-beads in.
# Setup failures (bd init) are rig breakage, NOT a caught mutation — never let
# them masquerade as red.
assert_scratch_bead_absent() {  # assert_scratch_bead_absent <mutation-label> <scratch-bead-id>
  local label="$1" bead_id="$2" real_ids
  # With no task database here, nothing can leak into it. Any other error of bd still fails below.
  if grep -qF 'no beads database found' < <(cd "$REPO_ROOT" && bd list --limit 1 2>&1); then
    echo "SELFTEST ok: '$label' (this repository has no task database)"; return
  fi
  if ! real_ids=$(cd "$REPO_ROOT" && bd list --label kb --status all --limit 0 --json 2>/dev/null | jq -r '.[].id'); then
    echo "SELFTEST FAIL: '$label' — 'bd list --label kb --status all --limit 0 --json' failed; cannot verify no leak"; rc=1
    return
  fi
  if grep -qxF "$bead_id" < <(printf '%s\n' "$real_ids"); then
    echo "SELFTEST FAIL: '$label' leaked scratch bead '$bead_id' into the real store"; rc=1
  else
    echo "SELFTEST ok: '$label' scratch bead '$bead_id' absent from real store (no leak)"
  fi
}

# Mutation 5: label outside the vocab file -> vocab-membership invariant fails.
SB5=$(mktemp -d)
if ! (cd "$SB5" && bd init --non-interactive >/dev/null 2>&1); then
  echo "SELFTEST FAIL: mutation-5 setup 'bd init' failed (rig broken, not a caught mutation)"; rc=1
elif ! bead5=$(cd "$SB5" && bd create "bad vocab word" -t task -l "kb,notavocabword" --defer +1d --silent 2>/dev/null); then
  echo "SELFTEST FAIL: mutation-5 setup 'bd create' failed (rig broken, not a caught mutation)"; rc=1
else
  expect_red "kb guard: label not in vocab" bash -c "cd '$SB5' && bash '$REPO_ROOT/scripts/check-kb-labels.sh'"
  assert_scratch_bead_absent "kb guard: label not in vocab" "$bead5"
fi
rm -rf "$SB5"

# Mutation 6: 'kb' with zero topic labels -> min-topic invariant fails.
SB6=$(mktemp -d)
if ! (cd "$SB6" && bd init --non-interactive >/dev/null 2>&1); then
  echo "SELFTEST FAIL: mutation-6 setup 'bd init' failed (rig broken, not a caught mutation)"; rc=1
elif ! bead6=$(cd "$SB6" && bd create "no topic label" -t task -l "kb" --defer +1d --silent 2>/dev/null); then
  echo "SELFTEST FAIL: mutation-6 setup 'bd create' failed (rig broken, not a caught mutation)"; rc=1
else
  expect_red "kb guard: no topic label beyond kb" bash -c "cd '$SB6' && bash '$REPO_ROOT/scripts/check-kb-labels.sh'"
  assert_scratch_bead_absent "kb guard: no topic label beyond kb" "$bead6"
fi
rm -rf "$SB6"

# Mutation 7: 4 topic labels, ALL valid vocab words -> max-cap invariant fails
# in isolation (a mix of valid+invalid labels would false-green by tripping
# the vocab check instead of the cap check).
SB7=$(mktemp -d)
if ! (cd "$SB7" && bd init --non-interactive >/dev/null 2>&1); then
  echo "SELFTEST FAIL: mutation-7 setup 'bd init' failed (rig broken, not a caught mutation)"; rc=1
elif ! bead7=$(cd "$SB7" && bd create "too many topics" -t task -l "kb,memory,hooks,positioning,skills-arch" --defer +1d --silent 2>/dev/null); then
  echo "SELFTEST FAIL: mutation-7 setup 'bd create' failed (rig broken, not a caught mutation)"; rc=1
else
  expect_red "kb guard: >3 topic labels" bash -c "cd '$SB7' && bash '$REPO_ROOT/scripts/check-kb-labels.sh'"
  assert_scratch_bead_absent "kb guard: >3 topic labels" "$bead7"
fi
rm -rf "$SB7"

# Mutation 8: check-kb-doc-reconciliation.sh (Task 8's doc<->bead guard) —
# a local research doc with no matching knowledge-bead must fail RED (a
# skipped capture); adding a bead whose metadata.doc matches the file must
# then pass GREEN, proving the guard discriminates rather than always
# failing. Scratch-isolated exactly like mutations 5-7: mktemp -d OUTSIDE the
# repo, `bd init` there, own throwaway .internal/research/ dir. Running the
# guard with CWD = the scratch dir makes BOTH its `bd list` auto-discovery
# AND its relative DIR=".internal/research" resolve entirely inside the
# scratch tree — the real store and the real .internal/research (which
# doesn't exist pre-Task-9) are never touched. Setup failures (bd init /
# mkdir / write) are rig breakage, NOT a caught mutation — never let them
# masquerade as red.
SB8=$(mktemp -d)
if ! (cd "$SB8" && bd init --non-interactive >/dev/null 2>&1); then
  echo "SELFTEST FAIL: mutation-8 setup 'bd init' failed (rig broken, not a caught mutation)"; rc=1
elif ! mkdir -p "$SB8/.internal/research"; then
  echo "SELFTEST FAIL: mutation-8 setup 'mkdir .internal/research' failed (rig broken, not a caught mutation)"; rc=1
elif ! echo "# orphan research doc" > "$SB8/.internal/research/orphan.md"; then
  echo "SELFTEST FAIL: mutation-8 setup 'write orphan.md' failed (rig broken, not a caught mutation)"; rc=1
else
  expect_red "kb doc-reconciliation: orphan doc, no bead" \
    bash -c "cd '$SB8' && bash '$REPO_ROOT/scripts/check-kb-doc-reconciliation.sh'"
  if ! bead8=$(cd "$SB8" && bd create "orphan doc control bead" -t task -l kb --defer +1d \
        --metadata '{"doc":".internal/research/orphan.md"}' --silent 2>/dev/null); then
    echo "SELFTEST FAIL: mutation-8 setup 'bd create' (control bead) failed (rig broken, not a caught mutation)"; rc=1
  else
    expect_green "kb doc-reconciliation: matching bead (control)" \
      bash -c "cd '$SB8' && bash '$REPO_ROOT/scripts/check-kb-doc-reconciliation.sh'"
    assert_scratch_bead_absent "kb doc-reconciliation: orphan doc" "$bead8"
    # Scoped-WARN check: a bead whose metadata.doc is an OPAQUE ref (no '/',
    # e.g. a bead-id/kv-key from the kv->beads migration) must NOT emit a
    # 'warn:' line — proves the WARN loop is path-shaped-scoped, not a bare
    # `[ -f "$d" ]` that false-warns on every opaque ref.
    if ! (cd "$SB8" && bd create "opaque-ref doc bead" -t task -l kb --defer +1d \
          --metadata '{"doc":"4l5v"}' --silent >/dev/null 2>&1); then
      echo "SELFTEST FAIL: mutation-8 setup 'bd create' (opaque-ref bead) failed (rig broken, not a caught mutation)"; rc=1
    # Capture, then grep (SC2337). `&&` keeps the old pipefail verdict: FAIL only when
    # the guard exits 0 and prints warn:.
    elif kbout=$(cd "$SB8" && bash "$REPO_ROOT/scripts/check-kb-doc-reconciliation.sh" 2>&1) \
         && grep -q '^warn:' < <(printf '%s\n' "$kbout"); then
      echo "SELFTEST FAIL: kb doc-reconciliation warned on an opaque (non-path) metadata.doc"; rc=1
    else
      echo "SELFTEST ok: kb doc-reconciliation: no warn on opaque (non-path) metadata.doc"
    fi
  fi
  # Leak check is artifact-scoped: the real repo legitimately HAS a populated
  # .internal/research/ (36 indexed docs post-8o3j.8), so directory existence
  # proves nothing — only the mutation's own file appearing there would.
  if [ -f "$REPO_ROOT/.internal/research/orphan.md" ]; then
    echo "SELFTEST FAIL: mutation-8 leaked orphan.md into real .internal/research (isolation broken)"; rc=1
  else
    echo "SELFTEST ok: mutation-8 orphan.md absent from real .internal/research (no leak)"
  fi
fi
rm -rf "$SB8"

# Mutation 9: check-kb-doc-reconciliation.sh's ADR loop (Task 7) — an orphan
# ADR under docs/decisions/ with no matching decision-bead must fail RED (a
# missed capture), parallel to mutation 8's research-doc check. Adding a
# matching decision-bead then passes GREEN (discrimination, not a bare
# always-fail). A third assertion proves the .kb-exclusions escape hatch
# (with a leading '# comment' line, exercising comment-line tolerance):
# listing a SEPARATE orphan's basename in .kb-exclusions suppresses the
# demand with no bead at all (used for the 2 sensitivity-parked ADRs,
# beads-superpowers-99pv). Scratch-isolated like mutation 8: mktemp -d
# OUTSIDE the repo, bd init there, a throwaway docs/decisions/ — deliberately
# WITHOUT a .internal/research/ dir at all. This is the exact scenario a
# code-review pass reproduced as broken pre-fix: the top-of-file SKIP used to
# be keyed to .internal/research alone, so a decisions-only checkout
# short-circuited to SKIP/exit-0 before the ADR loop ever ran. The corpora
# are now gated independently (each loop has its own `[ -d ]` guard); this
# rig's very setup — decisions dir present, research dir absent — is what
# proves the decoupling. Setup failures are rig breakage, NOT a caught
# mutation — never let them masquerade as red.
SB9=$(mktemp -d)
if ! (cd "$SB9" && bd init --non-interactive >/dev/null 2>&1); then
  echo "SELFTEST FAIL: mutation-9 setup 'bd init' failed (rig broken, not a caught mutation)"; rc=1
elif ! mkdir -p "$SB9/docs/decisions"; then
  echo "SELFTEST FAIL: mutation-9 setup 'mkdir docs/decisions' failed (rig broken, not a caught mutation)"; rc=1
elif ! echo "# orphan ADR" > "$SB9/docs/decisions/ADR-9999-test.md"; then
  echo "SELFTEST FAIL: mutation-9 setup 'write ADR-9999-test.md' failed (rig broken, not a caught mutation)"; rc=1
else
  expect_red "kb doc-reconciliation: orphan ADR, no decision-bead, no research dir (decoupling)" \
    bash -c "cd '$SB9' && bash '$REPO_ROOT/scripts/check-kb-doc-reconciliation.sh'"
  if ! bead9=$(cd "$SB9" && bd create "orphan ADR control bead" -t decision -l kb --defer +1d \
        --metadata '{"doc":"docs/decisions/ADR-9999-test.md"}' --silent 2>/dev/null); then
    echo "SELFTEST FAIL: mutation-9 setup 'bd create' (control bead) failed (rig broken, not a caught mutation)"; rc=1
  else
    expect_green "kb doc-reconciliation: matching decision-bead (control)" \
      bash -c "cd '$SB9' && bash '$REPO_ROOT/scripts/check-kb-doc-reconciliation.sh'"
    assert_scratch_bead_absent "kb doc-reconciliation: orphan ADR" "$bead9"
  fi
  if ! { printf '%s\n' "# comment line — tolerated, never matches a real basename" \
           "ADR-8888-excluded.md" > "$SB9/docs/decisions/.kb-exclusions" && \
         echo "# excluded orphan ADR" > "$SB9/docs/decisions/ADR-8888-excluded.md"; }; then
    echo "SELFTEST FAIL: mutation-9 setup 'write .kb-exclusions/ADR-8888-excluded.md' failed (rig broken, not a caught mutation)"; rc=1
  else
    expect_green "kb doc-reconciliation: exclusions-listed ADR needs no bead" \
      bash -c "cd '$SB9' && bash '$REPO_ROOT/scripts/check-kb-doc-reconciliation.sh'"
  fi
fi
if [ -f "$REPO_ROOT/docs/decisions/ADR-9999-test.md" ] || [ -f "$REPO_ROOT/docs/decisions/ADR-8888-excluded.md" ]; then
  echo "SELFTEST FAIL: mutation-9 leaked orphan ADR into real docs/decisions (isolation broken)"; rc=1
else
  echo "SELFTEST ok: mutation-9 orphan ADRs absent from real docs/decisions (no leak)"
fi
rm -rf "$SB9"

# Mutation 10: the ADR loop's glob (docs/decisions/ADR-*.md) must
# structurally exclude INDEX.md — no denylist. A scratch decisions-dir
# containing ONLY INDEX.md, with NO .internal/research/ dir at all (the real
# docs/decisions has exactly this shape: 55 ADR-*.md + INDEX.md), must pass
# GREEN with zero decision-beads — proving both that the glob itself (not an
# incidental absence of INDEX.md content) keeps INDEX.md out of scope, AND
# that a decisions-only checkout doesn't SKIP past the ADR loop. Scratch-
# isolated like mutation 9. Setup failures are rig breakage, NOT a caught
# mutation.
SB10=$(mktemp -d)
if ! (cd "$SB10" && bd init --non-interactive >/dev/null 2>&1); then
  echo "SELFTEST FAIL: mutation-10 setup 'bd init' failed (rig broken, not a caught mutation)"; rc=1
elif ! mkdir -p "$SB10/docs/decisions"; then
  echo "SELFTEST FAIL: mutation-10 setup 'mkdir docs/decisions' failed (rig broken, not a caught mutation)"; rc=1
elif ! echo "# index" > "$SB10/docs/decisions/INDEX.md"; then
  echo "SELFTEST FAIL: mutation-10 setup 'write INDEX.md' failed (rig broken, not a caught mutation)"; rc=1
else
  expect_green "kb doc-reconciliation: INDEX.md-only dir needs no decision-bead" \
    bash -c "cd '$SB10' && bash '$REPO_ROOT/scripts/check-kb-doc-reconciliation.sh'"
fi
rm -rf "$SB10"


# Mutation 12: check-model-genericization.sh (bd-1f5w) — a skill file carrying
# a hardcoded Claude model name must fail RED; the same content under the
# ADR-0041 reference-file allowlist must pass GREEN (proves the allowlist
# discriminates rather than always failing). Fixture-isolated: mktemp -d,
# guard invoked with an explicit search-root arg — the real skills/ tree is
# never touched. Setup failures are rig breakage, NOT a caught mutation.
SB12=$(mktemp -d)
if ! mkdir -p "$SB12/skills/some-skill" "$SB12/skills/using-superpowers/references"; then
  echo "SELFTEST FAIL: mutation-12 setup mkdir failed (rig broken, not a caught mutation)"; rc=1
else
  echo 'dispatch with model: "haiku"' > "$SB12/skills/some-skill/SKILL.md"
  expect_red "model genericization: hardcoded model name in skill" \
    bash "$REPO_ROOT/scripts/check-model-genericization.sh" "$SB12/skills"
  rm -f "$SB12/skills/some-skill/SKILL.md"
  echo 'dispatch with model: "haiku"' > "$SB12/skills/using-superpowers/references/claude-code.md"
  expect_green "model genericization: allowlisted reference file (control)" \
    bash "$REPO_ROOT/scripts/check-model-genericization.sh" "$SB12/skills"
fi
rm -rf "$SB12"

# Mutations 12 (cont.) and 12b: eval cases live in the top-level evals/, so
# nothing under skills/ is exempt from the model and askuser guards, whatever its
# folder is called. Each sub-case plants one violation in a fresh tree.
# plant_gen <guard> <violation> <rel-path> <expect_red|expect_green> <label> [extra root]
plant_gen() {
  local guard="$1" text="$2" rel="$3" verdict="$4" label="$5"; shift 5
  local sb; sb=$(mktemp -d)
  if ! mkdir -p "$sb/skills" "$(dirname "$sb/$rel")" || ! echo "$text" > "$sb/$rel"; then
    echo "SELFTEST FAIL: '$label' setup failed (rig broken, not a caught mutation)"; rc=1
  else
    local extra=(); [ "$#" -gt 0 ] && extra=("$sb/$1")
    "$verdict" "$label" bash "$REPO_ROOT/scripts/$guard" "$sb/skills" ${extra[@]+"${extra[@]}"}
  fi
  rm -rf "$sb"
}
for g in model askuser; do
  if [ "$g" = model ]; then guard=check-model-genericization.sh; text='dispatch with model: "haiku"'
  else guard=check-askuser-genericization.sh; text='ask with the AskUserQuestion tool'; fi
  plant_gen "$guard" "$text" skills/x/SKILL.md expect_red "$g genericization: skill file"
  plant_gen "$guard" "$text" skills/x/evals/c/prompt.md expect_red "$g genericization: evals dir inside a skill"
  plant_gen "$guard" "$text" evals/x/c/prompt.md expect_green "$g genericization: top-level eval case (control)"
done
plant_gen check-model-genericization.sh 'dispatch with model: "haiku"' claude/skills/x/SKILL.md \
  expect_red "model genericization: a second root" claude/skills

# Mutation 13: check-convention-sync.sh (ADR-0058) — a repo copy whose
# brainstorming/SKILL.md loses the KB read-depth fragment must fail RED; the
# unmutated copy must pass GREEN (proves the KB_SITES block discriminates).
# Fixture-isolated: the tracked guard-relevant slice is copied into mktemp -d
# preserving relative paths; the real tree is never touched. Setup failures
# are rig breakage, NOT a caught mutation.
SB13=$(mktemp -d)
if ! (cd "$REPO_ROOT" && git ls-files -z skills .claude/skills hooks AGENTS.md scripts/check-convention-sync.sh | tar --null -T - -cf - | tar -xf - -C "$SB13"); then
  echo "SELFTEST FAIL: mutation-13 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  grep -v -- "hits are pointers, not knowledge" "$SB13/skills/brainstorming/SKILL.md" > "$SB13/skills/brainstorming/SKILL.md.tmp" \
    && mv -f "$SB13/skills/brainstorming/SKILL.md.tmp" "$SB13/skills/brainstorming/SKILL.md"
  expect_red "convention-sync: stripped KB read-depth fragment" \
    bash "$SB13/scripts/check-convention-sync.sh"
  cp -f "$REPO_ROOT/skills/brainstorming/SKILL.md" "$SB13/skills/brainstorming/SKILL.md"
  expect_green "convention-sync: unmutated copy (control)" \
    bash "$SB13/scripts/check-convention-sync.sh"
fi
rm -rf "$SB13"

# Mutation 14: CB-4 memory-convention line — a NON-signature clause reworded at one site
# must fail RED (proves assert_line_identical catches full-line drift, not just the signature
# slice). Same fixture-isolation as Mutation 13; the real tree is never touched.
SB14=$(mktemp -d)
if ! (cd "$REPO_ROOT" && git ls-files -z skills .claude/skills hooks AGENTS.md scripts/check-convention-sync.sh | tar --null -T - -cf - | tar -xf - -C "$SB14"); then
  echo "SELFTEST FAIL: mutation-14 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  # Reword the non-signature 'pick another' clause of the CB-4 line at ONE site.
  sed 's/pick another/choose another/' \
    "$SB14/skills/test-driven-development/SKILL.md" > "$SB14/skills/test-driven-development/SKILL.md.tmp" \
    && mv -f "$SB14/skills/test-driven-development/SKILL.md.tmp" "$SB14/skills/test-driven-development/SKILL.md"
  # Rig-broken guard (stress-test P2): the sed MUST have changed the file; a stale target
  # string would silently no-op and masquerade as a guard regression.
  if cmp -s "$SB14/skills/test-driven-development/SKILL.md" "$REPO_ROOT/skills/test-driven-development/SKILL.md"; then
    echo "SELFTEST FAIL: mutation-14 changed nothing (stale fixture, not a caught mutation)"; rc=1
  fi
  expect_red "convention-sync: CB-4 non-signature clause reworded at one site" \
    bash "$SB14/scripts/check-convention-sync.sh"
  cp -f "$REPO_ROOT/skills/test-driven-development/SKILL.md" "$SB14/skills/test-driven-development/SKILL.md"
  expect_green "convention-sync: CB-4 unmutated copy (control)" \
    bash "$SB14/scripts/check-convention-sync.sh"
fi
rm -rf "$SB14"

# Mutation 14b: the save block — its closing word changed in one block must fail RED. No
# other check reads that line, and with it changed the block no longer ends where it says.
SB14B=$(mktemp -d)
if ! (cd "$REPO_ROOT" && git ls-files -z skills .claude/skills hooks AGENTS.md scripts/check-convention-sync.sh | tar --null -T - -cf - | tar -xf - -C "$SB14B"); then
  echo "SELFTEST FAIL: mutation-14b setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  sed 's/^LESSON$/LESSONS/' \
    "$SB14B/skills/writing-plans/SKILL.md" > "$SB14B/skills/writing-plans/SKILL.md.tmp" \
    && mv -f "$SB14B/skills/writing-plans/SKILL.md.tmp" "$SB14B/skills/writing-plans/SKILL.md"
  if cmp -s "$SB14B/skills/writing-plans/SKILL.md" "$REPO_ROOT/skills/writing-plans/SKILL.md"; then
    echo "SELFTEST FAIL: mutation-14b changed nothing (stale fixture, not a caught mutation)"; rc=1
  fi
  expect_red "convention-sync: save text changed in one block" \
    bash "$SB14B/scripts/check-convention-sync.sh"
  cp -f "$REPO_ROOT/skills/writing-plans/SKILL.md" "$SB14B/skills/writing-plans/SKILL.md"
  expect_green "convention-sync: save text unmutated copy (control)" \
    bash "$SB14B/scripts/check-convention-sync.sh"
fi
rm -rf "$SB14B"

# Mutation 14c: the rule on words in a name, gone from all copies at once. They stay the same,
# so only the check that the words are there can fail RED.
SB14C=$(mktemp -d)
if ! (cd "$REPO_ROOT" && git ls-files -z skills .claude/skills hooks AGENTS.md scripts/check-convention-sync.sh | tar --null -T - -cf - | tar -xf - -C "$SB14C"); then
  echo "SELFTEST FAIL: mutation-14c setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  sites14c=0
  for f in "$SB14C"/skills/*/SKILL.md "$SB14C"/.claude/skills/*/SKILL.md; do
    grep -qF ' No word such as token or key in the name: the start hides it.' "$f" || continue
    sed 's/ No word such as token or key in the name: the start hides it\.//' "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
    sites14c=$((sites14c + 1))
  done
  if [ "$sites14c" -ne 17 ]; then
    echo "SELFTEST FAIL: mutation-14c changed $sites14c files, not 17 (stale fixture, not a caught mutation)"; rc=1
  fi
  expect_red "convention-sync: rule on words in a name gone from every copy" \
    bash "$SB14C/scripts/check-convention-sync.sh"
fi
rm -rf "$SB14C"

# Mutation 15: CB-3 Capture-gate block — a NON-signature line reworded at one site must fail
# RED (proves assert_block_identical catches block drift beyond the signature line).
SB15=$(mktemp -d)
if ! (cd "$REPO_ROOT" && git ls-files -z skills .claude/skills hooks AGENTS.md scripts/check-convention-sync.sh | tar --null -T - -cf - | tar -xf - -C "$SB15"); then
  echo "SELFTEST FAIL: mutation-15 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  # Reword the non-signature 'Both' option description inside the Capture-gate JSON at ONE site.
  sed 's/A lasting decision and a lesson worth reusing/A lasting decision plus a reusable lesson/' \
    "$SB15/skills/writing-plans/SKILL.md" > "$SB15/skills/writing-plans/SKILL.md.tmp" \
    && mv -f "$SB15/skills/writing-plans/SKILL.md.tmp" "$SB15/skills/writing-plans/SKILL.md"
  # Rig-broken guard (stress-test P2): confirm the mutation actually landed inside the block.
  if cmp -s "$SB15/skills/writing-plans/SKILL.md" "$REPO_ROOT/skills/writing-plans/SKILL.md"; then
    echo "SELFTEST FAIL: mutation-15 changed nothing (stale fixture, not a caught mutation)"; rc=1
  fi
  expect_red "convention-sync: CB-3 non-signature line reworded at one site" \
    bash "$SB15/scripts/check-convention-sync.sh"
  cp -f "$REPO_ROOT/skills/writing-plans/SKILL.md" "$SB15/skills/writing-plans/SKILL.md"
  expect_green "convention-sync: CB-3 unmutated copy (control)" \
    bash "$SB15/scripts/check-convention-sync.sh"
fi
rm -rf "$SB15"

# Mutation 15b: the save routing line under the Capture gate — reworded at one site must fail
# RED. It is outside the CB-3 block, so only its own line check reads it.
SB15B=$(mktemp -d)
if ! (cd "$REPO_ROOT" && git ls-files -z skills .claude/skills hooks AGENTS.md scripts/check-convention-sync.sh | tar --null -T - -cf - | tar -xf - -C "$SB15B"); then
  echo "SELFTEST FAIL: mutation-15b setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  sed 's/merge every fact/merge each fact/' \
    "$SB15B/skills/stress-test/SKILL.md" > "$SB15B/skills/stress-test/SKILL.md.tmp" \
    && mv -f "$SB15B/skills/stress-test/SKILL.md.tmp" "$SB15B/skills/stress-test/SKILL.md"
  if cmp -s "$SB15B/skills/stress-test/SKILL.md" "$REPO_ROOT/skills/stress-test/SKILL.md"; then
    echo "SELFTEST FAIL: mutation-15b changed nothing (stale fixture, not a caught mutation)"; rc=1
  fi
  expect_red "convention-sync: save routing line reworded at one site" \
    bash "$SB15B/scripts/check-convention-sync.sh"
  cp -f "$REPO_ROOT/skills/stress-test/SKILL.md" "$SB15B/skills/stress-test/SKILL.md"
  expect_green "convention-sync: save routing unmutated copy (control)" \
    bash "$SB15B/scripts/check-convention-sync.sh"
fi
rm -rf "$SB15B"

# Mutation 16: strip the CB-3 start-anchor line at ALL CB-3 sites — extraction yields empty at
# every site; the guard must NOT pass vacuously. Must fail RED (anti-vacuous guard).
SB16=$(mktemp -d)
if ! (cd "$REPO_ROOT" && git ls-files -z skills .claude/skills hooks AGENTS.md scripts/check-convention-sync.sh | tar --null -T - -cf - | tar -xf - -C "$SB16"); then
  echo "SELFTEST FAIL: mutation-16 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  for s in brainstorming writing-plans stress-test systematic-debugging; do
    grep -v -- "present the Capture gate" "$SB16/skills/$s/SKILL.md" > "$SB16/skills/$s/SKILL.md.tmp" \
      && mv -f "$SB16/skills/$s/SKILL.md.tmp" "$SB16/skills/$s/SKILL.md"
  done
  # Rig-broken guard (stress-test P2): confirm the anchor strip actually landed at a
  # representative site; a renamed anchor would silently no-op.
  if cmp -s "$SB16/skills/brainstorming/SKILL.md" "$REPO_ROOT/skills/brainstorming/SKILL.md"; then
    echo "SELFTEST FAIL: mutation-16 changed nothing (stale anchor, not a caught mutation)"; rc=1
  fi
  expect_red "convention-sync: CB-3 anchor stripped at all sites (anti-vacuous)" \
    bash "$SB16/scripts/check-convention-sync.sh"
fi
rm -rf "$SB16"

# Mutation 17: test-sdd-structure.sh (Task 6) — deleting the SDD skill's
# breaker-trip.md context-pointer target must fail RED (dangling pointer);
# the unmutated copy must pass GREEN (control, proves discrimination).
# Fixture-isolated by direct copy (not git ls-files, like mutations 13-16):
# the guard script tests/skills/test-sdd-structure.sh is new in this same
# task and may not be tracked yet when this selftest runs, so git ls-files
# would silently omit it and understate the fixture. Copying
# skills/subagent-driven-development/, the guard script, and
# skills/using-superpowers/references/ (the cross-skill pointer target that
# SKILL.md cites, which the guard resolves for real) by explicit path
# into mktemp -d, preserving the guard's expected ROOT-relative layout
# (tests/skills/<script> + skills/<dir>), reproduces exactly what the guard
# resolves via "$(dirname "$0")/../..". The real tree is never touched.
SB17=$(mktemp -d)
if ! mkdir -p "$SB17/skills" "$SB17/tests/skills"; then
  echo "SELFTEST FAIL: mutation-17 setup mkdir failed (rig broken, not a caught mutation)"; rc=1
elif ! cp -rf "$REPO_ROOT/skills/subagent-driven-development" "$SB17/skills/subagent-driven-development"; then
  echo "SELFTEST FAIL: mutation-17 setup copy skill dir failed (rig broken, not a caught mutation)"; rc=1
elif ! cp -f "$REPO_ROOT/tests/skills/test-sdd-structure.sh" "$SB17/tests/skills/test-sdd-structure.sh"; then
  echo "SELFTEST FAIL: mutation-17 setup copy guard script failed (rig broken, not a caught mutation)"; rc=1
elif ! mkdir -p "$SB17/skills/using-superpowers" || ! cp -rf "$REPO_ROOT/skills/using-superpowers/references" "$SB17/skills/using-superpowers/references"; then
  echo "SELFTEST FAIL: mutation-17 setup copy using-superpowers references failed (rig broken, not a caught mutation)"; rc=1
elif ! mkdir -p "$SB17/skills/executing-plans" || ! cp -Rf "$REPO_ROOT/skills/executing-plans/references" "$SB17/skills/executing-plans/references"; then
  echo "SELFTEST FAIL: mutation-17 setup copy executing-plans references failed (rig broken, not a caught mutation)"; rc=1
else
  rm -f "$SB17/skills/subagent-driven-development/references/breaker-trip.md"
  expect_red "sdd structure: dangling breaker-trip.md pointer" \
    bash "$SB17/tests/skills/test-sdd-structure.sh"
  cp -f "$REPO_ROOT/skills/subagent-driven-development/references/breaker-trip.md" \
    "$SB17/skills/subagent-driven-development/references/breaker-trip.md"
  expect_green "sdd structure: pointer target restored (control)" \
    bash "$SB17/tests/skills/test-sdd-structure.sh"
fi
rm -rf "$SB17"

# Mutation 18: test-sdd-structure.sh (Task 6) — pushing SDD's SKILL.md past
# the 500-line C1 budget must fail RED; the unmutated copy must pass GREEN
# (control). Same fixture-isolation as mutation 17 (including the copied
# skills/using-superpowers/references/ cross-skill pointer target).
SB18=$(mktemp -d)
if ! mkdir -p "$SB18/skills" "$SB18/tests/skills"; then
  echo "SELFTEST FAIL: mutation-18 setup mkdir failed (rig broken, not a caught mutation)"; rc=1
elif ! cp -rf "$REPO_ROOT/skills/subagent-driven-development" "$SB18/skills/subagent-driven-development"; then
  echo "SELFTEST FAIL: mutation-18 setup copy skill dir failed (rig broken, not a caught mutation)"; rc=1
elif ! cp -f "$REPO_ROOT/tests/skills/test-sdd-structure.sh" "$SB18/tests/skills/test-sdd-structure.sh"; then
  echo "SELFTEST FAIL: mutation-18 setup copy guard script failed (rig broken, not a caught mutation)"; rc=1
elif ! mkdir -p "$SB18/skills/using-superpowers" || ! cp -rf "$REPO_ROOT/skills/using-superpowers/references" "$SB18/skills/using-superpowers/references"; then
  echo "SELFTEST FAIL: mutation-18 setup copy using-superpowers references failed (rig broken, not a caught mutation)"; rc=1
elif ! mkdir -p "$SB18/skills/executing-plans" || ! cp -Rf "$REPO_ROOT/skills/executing-plans/references" "$SB18/skills/executing-plans/references"; then
  echo "SELFTEST FAIL: mutation-18 setup copy executing-plans references failed (rig broken, not a caught mutation)"; rc=1
else
  n=$(grep -c '' "$SB18/skills/subagent-driven-development/SKILL.md"); for _ in $(seq "$n" 499); do echo >> "$SB18/skills/subagent-driven-development/SKILL.md"; done
  expect_red "sdd structure: SKILL.md over the 500-line budget" \
    bash "$SB18/tests/skills/test-sdd-structure.sh"
  cp -f "$REPO_ROOT/skills/subagent-driven-development/SKILL.md" \
    "$SB18/skills/subagent-driven-development/SKILL.md"
  expect_green "sdd structure: SKILL.md back under budget (control)" \
    bash "$SB18/tests/skills/test-sdd-structure.sh"
fi
rm -rf "$SB18"

# Mutation 12c (phnsv): a root given as skills/ or skills// behaves as skills:
# the allowlisted reference passes, and a skill file fails.
for g in model askuser; do
  if [ "$g" = model ]; then guard=check-model-genericization.sh; text='dispatch with model: "haiku"'
  else guard=check-askuser-genericization.sh; text='ask with the AskUserQuestion tool'; fi
  for slash in / //; do
    SBT=$(mktemp -d)
    if ! mkdir -p "$SBT/skills/x" "$SBT/skills/using-superpowers/references" \
       || ! echo "$text" > "$SBT/skills/using-superpowers/references/claude-code.md"; then
      echo "SELFTEST FAIL: '$g genericization: root skills$slash' setup failed (rig broken, not a caught mutation)"; rc=1
    else
      if [ "$slash" = / ]; then
        expect_green "$g genericization: allowlisted reference with root skills$slash (control)" \
          bash "$REPO_ROOT/scripts/$guard" "$SBT/skills$slash"
      fi
      if echo "$text" > "$SBT/skills/x/SKILL.md"; then
        expect_red "$g genericization: skill file with root skills$slash" \
          bash "$REPO_ROOT/scripts/$guard" "$SBT/skills$slash"
      else
        echo "SELFTEST FAIL: '$g genericization: root skills$slash' skill-file setup failed (rig broken)"; rc=1
      fi
    fi
    rm -rf "$SBT"
  done
done

# Mutation 19 (5v8y3): test-diagnosing-superpowers-contract.sh exempts no file of
# the skill, so skill text or a binary file in a dir named evals fails it.
# Control: the unmutated copy passes.
SB19=$(mktemp -d)
DG19="$SB19/a\\b/skills/diagnosing-superpowers"   # a \ in the path: awk -v would mangle it
# shellcheck disable=SC2317,SC2329  # invoked indirectly, as a command word of expect_*
dg_contract() { bash "$SB19/a\\b/tests/skills/test-diagnosing-superpowers-contract.sh"; }
if ! mkdir -p "$SB19/a\\b/skills" "$SB19/a\\b/tests/skills" \
   || ! cp -Rf "$REPO_ROOT/skills/diagnosing-superpowers" "$SB19/a\\b/skills/" \
   || ! mkdir -p "$SB19/a\\b/evals" \
   || ! cp -Rf "$REPO_ROOT/evals/diagnosing-superpowers" "$SB19/a\\b/evals/" \
   || ! cp -f "$REPO_ROOT/tests/skills/test-diagnosing-superpowers-contract.sh" \
        "$REPO_ROOT/tests/skills/diagnosing-superpowers-approved-commands.txt" "$SB19/a\\b/tests/skills/"; then
  echo "SELFTEST FAIL: mutation-19 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  expect_green "diagnosing contract: unmutated copy (control)" dg_contract
  if mkdir -p "$DG19/references/evals" && printf 'Ask the user first.\0\n' > "$DG19/references/evals/zz-note.bin"; then
    expect_red "diagnosing contract: a binary file in an evals/ dir" dg_contract
  else echo "SELFTEST FAIL: mutation-19 nested binary plant failed (rig broken)"; rc=1; fi
  rm -f "$DG19/references/evals/zz-note.bin"
  if mkdir -p "$DG19/references/evals" && echo 'Ask the user first.' > "$DG19/references/evals/zz-note.md"; then
    expect_red "diagnosing contract: skill text in an evals/ dir" dg_contract
  else echo "SELFTEST FAIL: mutation-19 nested plant failed (rig broken)"; rc=1; fi
fi
rm -rf "$SB19"

# Mutation 20 (k115b): the session-start hook detects bd 1.4.0's schema refusal by
# its signature tokens. Control: the unmutated copy passes the notice test; with
# the tokens mutated away the detection misses and the test goes RED.
SB20=$(mktemp -d)
# shellcheck disable=SC2317,SC2329  # invoked indirectly, as a command word of expect_*
sr_notice() { bash "$SB20/tests/hooks/test-schema-refusal-notice.sh"; }
if ! mkdir -p "$SB20/skills/using-superpowers" "$SB20/tests/hooks" \
   || ! cp -Rf "$REPO_ROOT/hooks" "$SB20/" \
   || ! cp -f "$REPO_ROOT/skills/using-superpowers/SKILL.md" "$SB20/skills/using-superpowers/" \
   || ! cp -f "$REPO_ROOT/tests/hooks/test-schema-refusal-notice.sh" "$SB20/tests/hooks/"; then
  echo "SELFTEST FAIL: mutation-20 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  expect_green "schema-refusal notice: unmutated copy (control)" sr_notice
  if sed 's/human_decision_required/xx-mutated-xx/g; s/this bd release uses schema v/xx-mutated-xx/g' \
       "$SB20/hooks/session-start" > "$SB20/hooks/session-start.new" \
     && mv -f "$SB20/hooks/session-start.new" "$SB20/hooks/session-start" \
     && grep -q xx-mutated-xx "$SB20/hooks/session-start"; then
    expect_red "schema-refusal notice: signature tokens mutated" sr_notice
  else echo "SELFTEST FAIL: mutation-20 plant failed (rig broken)"; rc=1; fi
fi
rm -rf "$SB20"

# Mutation 21: check-agents-import.sh fails when CLAUDE.md holds its own text, or
# when AGENTS.md is a link.
SB21=$(mktemp -d)
if ! cp -f "$REPO_ROOT/AGENTS.md" "$REPO_ROOT/CLAUDE.md" "$SB21/"; then
  echo "SELFTEST FAIL: mutation-21 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  expect_green "agents import: unmutated copy (control)" bash "$REPO_ROOT/scripts/check-agents-import.sh" "$SB21"
  echo "- a second copy of a rule" >> "$SB21/CLAUDE.md"
  expect_red "agents import: CLAUDE.md holds instructions" bash "$REPO_ROOT/scripts/check-agents-import.sh" "$SB21"
  echo "@AGENTS.md" > "$SB21/CLAUDE.md"
  mv -f "$SB21/AGENTS.md" "$SB21/real.md"; ln -s real.md "$SB21/AGENTS.md"
  expect_red "agents import: AGENTS.md is a link" bash "$REPO_ROOT/scripts/check-agents-import.sh" "$SB21"
fi
rm -rf "$SB21"

# Mutation 22: check-plain-characters.sh fails on an em dash or an emoji in a skill.
SB22=$(mktemp -d)
mkdir -p "$SB22/scripts" "$SB22/tests/skills" "$SB22/skills/demo"
if ! cp -f "$REPO_ROOT/scripts/check-plain-characters.sh" "$SB22/scripts/" \
   || ! cp -f "$REPO_ROOT/tests/skills/test-diagnosing-superpowers-contract.sh" "$SB22/tests/skills/"; then
  echo "SELFTEST FAIL: mutation-22 setup copy failed (rig broken, not a caught mutation)"; rc=1
else
  echo "Plain text, with an arrow →" > "$SB22/skills/demo/SKILL.md"
  expect_green "plain characters: plain skill (control)" bash "$SB22/scripts/check-plain-characters.sh"
  printf 'One thing \342\200\224 another\n' > "$SB22/skills/demo/SKILL.md"
  expect_red "plain characters: em dash" bash "$SB22/scripts/check-plain-characters.sh"
  printf '\342\234\205 Done\n' > "$SB22/skills/demo/SKILL.md"
  expect_red "plain characters: emoji" bash "$SB22/scripts/check-plain-characters.sh"
fi
rm -rf "$SB22"

# Mutation 23: check-docs-tables.sh fails on a command in a table, and on no other cell.
SB23=$(mktemp -d)
printf '| Name | What |\n|---|---|\n| `.beads/config.yaml` | A file |\n\n```bash\nbd init | cat\n```\n' > "$SB23/page.md"
expect_green "commands in tables: a file name (control)" bash "$REPO_ROOT/scripts/check-docs-tables.sh" "$SB23/page.md"
printf '| Agent | Run |\n|---|---|\n| Codex | `codex plugin install x` |\n' > "$SB23/page.md"
expect_red "commands in tables: an install command" bash "$REPO_ROOT/scripts/check-docs-tables.sh" "$SB23/page.md"
rm -rf "$SB23"

# Mutation 24: check-picture-letters.sh fails on letters that the text never names, and on a named letter with no part.
SB24=$(mktemp -d)
cp -f "$REPO_ROOT/docs/assets/understand/memory.svg" "$SB24/memory.svg"; cp -f "$REPO_ROOT/docs/assets/install.svg" "$SB24/plain.svg"
echo '![x](memory.svg) The tidy-up (D) sorts the memories (B).' > "$SB24/page.md"
expect_green "picture letters: named and drawn (control)" bash "$REPO_ROOT/scripts/check-picture-letters.sh" "$SB24/page.md"
echo '![x](memory.svg) The tidy-up sorts the memories.' > "$SB24/page.md"
expect_red "picture letters: drawn, never named" bash "$REPO_ROOT/scripts/check-picture-letters.sh" "$SB24/page.md"
echo '![x](plain.svg) Install bd (A).' > "$SB24/page.md"
expect_red "picture letters: named, not drawn" bash "$REPO_ROOT/scripts/check-picture-letters.sh" "$SB24/page.md"
rm -rf "$SB24"

# Mutation 25: check-question-evals.py fails when a question with choices has no eval, or its eval misses a choice.
SB25=$(mktemp -d)
mkdir -p "$SB25/skills/demo" "$SB25/evals/demo/demo-choice/graders"
printf '```json\n{"questions": [{"header": "Review", "options": [{"label": "Test it (Recommended)"}, {"label": "Go on"}]}]}\n```\n' > "$SB25/skills/demo/SKILL.md"
echo 'The question "Review" has "Test it" and "Go on".' > "$SB25/evals/demo/demo-choice/graders/every-choice.md"
expect_green "question evals: every choice named (control)" python3 -I "$REPO_ROOT/scripts/check-question-evals.py" "$SB25"
echo 'The question "Review" has "Go on".' > "$SB25/evals/demo/demo-choice/graders/every-choice.md"
expect_red "question evals: a choice is missing" python3 -I "$REPO_ROOT/scripts/check-question-evals.py" "$SB25"
rm -f "$SB25/evals/demo/demo-choice/graders/every-choice.md"
expect_red "question evals: no eval" python3 -I "$REPO_ROOT/scripts/check-question-evals.py" "$SB25"
rm -rf "$SB25"

# Mutation 26: check-handovers.py fails when a handover is not on the list, or its line on the list is wrong.
# It also fails when a skill that an agent can start is in no session, even if it hands over to nobody.
SB26=$(mktemp -d)
mkdir -p "$SB26/skills/alpha" "$SB26/skills/beta" "$SB26/skills/gamma-ray" "$SB26/scripts" "$SB26/evals/alpha/demo/graders"
handovers() { python3 -I "$REPO_ROOT/scripts/check-handovers.py" "$SB26" "$@"; }
list26() { printf '%s\n' "$@" > "$SB26/scripts/handovers.txt"; }
# A longer word, a path, and a plain name with no hyphen are no handover.
printf 'Invoke beads-superpowers:beta now.\nSee my-gamma-ray, gamma-ray-x, gamma-rays, x/gamma-ray and gamma-ray/x.md.\n' > "$SB26/skills/alpha/SKILL.md"
echo '**Called by:** **alpha**' > "$SB26/skills/beta/SKILL.md"
echo 'Unlike beta, this one waits.' > "$SB26/skills/gamma-ray/SKILL.md"
echo 'tags: [demo, session]' > "$SB26/evals/alpha/demo/prompt.md"
echo 'input_match: "alpha"' > "$SB26/evals/alpha/demo/graders/first.md"
echo 'input_match: "beta"' > "$SB26/evals/alpha/demo/graders/second.md"
good26=('alpha beta session:demo' 'beta alpha mention:listed as a caller' 'gamma-ray alone session:demo')
echo 'input_match: "gamma-ray"' > "$SB26/evals/alpha/demo/graders/third.md"
list26 "${good26[@]}"
expect_green "handovers: a session, and a mention with a reason (control)" handovers --release
expect_red "handovers: an argument that is not known" handovers --relase
list26 'alpha beta session:demo' "${good26[2]}"
expect_red "handovers: a pair with no line" handovers
list26 "${good26[@]}" 'beta gamma-ray later:a-day'
expect_red "handovers: a line with no pair" handovers
list26 "${good26[@]}" 'alpha beta session:demo'
expect_red "handovers: a line that is there twice" handovers
list26 'alpha beta sesion:demo' "${good26[@]:1}"
expect_red "handovers: a kind that is misspelled" handovers
list26 'alpha beta session:demo' 'beta alpha mention:' "${good26[2]}"
expect_red "handovers: a mention with no reason" handovers
list26 'alpha beta later:' "${good26[@]:1}"
expect_red "handovers: later with no session" handovers
list26 'alpha beta later:a-day' "${good26[@]:1}"
expect_green "handovers: later, before a release (control)" handovers
expect_red "handovers: later, at a release" handovers --release
list26 "${good26[@]:0:2}"
expect_red "handovers: a skill that is in no session" handovers
list26 "${good26[@]:0:2}" 'gamma-ray alone later:a-day'
expect_green "handovers: a skill alone, before a release (control)" handovers
expect_red "handovers: a skill alone, at a release" handovers --release
list26 "${good26[@]:0:2}" 'gamma-ray alone mention:it is small'
expect_red "handovers: a skill alone needs a session, not a reason" handovers
list26 "${good26[@]}" 'delta alone later:a-day'
expect_red "handovers: a line for a skill that is gone" handovers
list26 "${good26[@]:0:2}"
printf -- '---\nname: gamma-ray\ndisable-model-invocation: true\n---\nUnlike beta, this one waits.\n' > "$SB26/skills/gamma-ray/SKILL.md"
expect_green "handovers: a skill that only the user starts needs no session (control)" handovers
echo 'Unlike beta, this one waits.' > "$SB26/skills/gamma-ray/SKILL.md"
list26 "${good26[@]}"
echo 'Run gamma-ray first.' >> "$SB26/skills/beta/SKILL.md"
expect_red "handovers: a name with a hyphen, in plain text" handovers
echo '**Called by:** **alpha**' > "$SB26/skills/beta/SKILL.md"
echo 'See `beta`.' >> "$SB26/skills/gamma-ray/SKILL.md"
expect_red "handovers: a name in backticks" handovers
echo 'Unlike beta, this one waits.' > "$SB26/skills/gamma-ray/SKILL.md"
echo 'tags: [session-handoff]' > "$SB26/evals/alpha/demo/prompt.md"
expect_red "handovers: the eval is not a session" handovers
echo 'tags: [session]' > "$SB26/evals/alpha/demo/prompt.md"
printf 'input_match: "beta"\nmin: 0\nmax: 0\n' > "$SB26/evals/alpha/demo/graders/second.md"
expect_red "handovers: the session only checks that the next skill never starts" handovers
rm -f "$SB26/evals/alpha/demo/graders/second.md"
expect_red "handovers: the session does not name both skills" handovers
# An empty skills/ and an empty list: only the check for that can fail.
mv "$SB26/skills" "$SB26/old-skills"
mkdir "$SB26/skills"
list26 ''
expect_red "handovers: no skill to read" handovers
rm -rf "$SB26"

# Mutation 27: check-bd-options.py fails on an option of bd, or a field of its files, that the list does not
# hold, and on a line of the list that no skill uses. Help, and the options of other commands, never count.
SB27=$(mktemp -d)
mkdir -p "$SB27/skills/demo" "$SB27/hooks"
CHECK27=(python3 -I "$REPO_ROOT/scripts/check-bd-options.py" "$SB27")
skill27() { printf '%s\n' "$@" > "$SB27/skills/demo/SKILL.md"; }
list27() { printf '%s\n' "$@" > "$SB27/list.txt"; }
list27 '# a comment' 'create --parent' 'file parent_key' 'global -C'
ALLOWED27=('Run `bd create "x" --parent <id>`.' '{"parent_key": "epic"}' 'Run `bd -C x ready`.')
skill27 "${ALLOWED27[@]}" 'See `bd create --help` and `bd help --doc create`. Then `bd ready; git push --force` and `bd show | head -n 3`.' 'Write "bd create" --loud here.'
expect_green "bd options: only what the list holds (control)" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" 'Run `bd create "x" --labels y`.'
expect_red "bd options: one option too many" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" 'bd create "a; b | c" \' '  --labels y'
expect_red "bd options: on the next line, after a title with signs in it" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" 'bd create "a" \' '  --parent p \' '  --labels y'
expect_red "bd options: on the third line of a command" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" 'Run `bd -C .worktrees/x create "x" --labels y`.'
expect_red "bd options: after a global option" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" '"bd close <id> --suggest-next" [shape=box];'
expect_red "bd options: in quotes, as a flow chart writes it" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" 'Run `bd create "x" --parent <a|b> --labels y`.'
expect_red "bd options: after a placeholder with a choice" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" 'Run `bd --readonly ready`.'
expect_red "bd options: a global option" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" 'Run `bd create "x" -p2`.'
expect_red "bd options: with its value joined on" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}" '{"from_key": "b"}'
expect_red "bd options: one field of a file too many" "${CHECK27[@]}" --list "$SB27/list.txt"
skill27 "${ALLOWED27[@]}"; echo 'bd prime --hook-json' > "$SB27/hooks/session-start"
expect_red "bd options: one too many in a hook" "${CHECK27[@]}" --list "$SB27/list.txt"
rm -f "$SB27/hooks/session-start"; list27 'create --parent' 'file parent_key' 'global -C' 'close --force'
expect_red "bd options: a line that nothing uses" "${CHECK27[@]}" --list "$SB27/list.txt"
rm -f "$SB27/skills/demo/SKILL.md"; list27 '# empty'
expect_red "bd options: no file to read" "${CHECK27[@]}" --list "$SB27/list.txt"
rm -rf "$SB27"

exit "$rc"
