#!/usr/bin/env bash
# Guard-the-guards for tests/skills/test-skill-references.sh. Each mutation runs
# in a fixture-isolated copy (mktemp -d, ROOT-relative layout) and must turn the
# test RED with ITS OWN tag (FAIL C1..C9); any other tag is a rig error, so a
# mutation proves a check only if that check is what went red. Controls stay GREEN.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SKILLS=(subagent-driven-development executing-plans brainstorming)
fails=0
FIX=""
trap 'if [ -n "$FIX" ]; then rm -rf "$FIX"; fi' EXIT

WD=skills/executing-plans
REG=tests/skills/skill-references-moved

stage() {  # rebuild a pristine fixture
  if [ -n "$FIX" ]; then rm -rf "$FIX"; fi
  FIX="$(mktemp -d)"
  mkdir -p "$FIX/skills/using-superpowers" "$FIX/tests/skills" || return 1
  local s
  for s in "${SKILLS[@]}"; do
    cp -rf "$ROOT/skills/$s" "$FIX/skills/$s" || return 1
  done
  cp -rf "$ROOT/skills/using-superpowers/references" "$FIX/skills/using-superpowers/references" || return 1
  cp -f "$ROOT/tests/skills/test-skill-references.sh" "$FIX/tests/skills/test-skill-references.sh" || return 1
  cp -rf "$ROOT/tests/skills/skill-references-moved" "$FIX/$REG" || return 1
}

# add_entry <name> <total-lines> <with-contents:yes|no> [gist] [wrap:yes|no]: a valid
# registry file in the fixture skill ($WD), its pointer line in SKILL.md, and its
# registry entry. gist overrides the pointer's gist; wrap=yes wraps "Read this when".
add_entry() {
  local name="$1" total="$2" contents="$3" gist="${4-keep the rule that guards the thing well.}" wrap="${5:-no}"
  local f="$FIX/$WD/references/$1.md" i
  {
    printf '# Good File\n\n'
    if [ "$wrap" = yes ]; then
      printf 'Read this when you are exercising the structure test and\nthis sentence wraps onto a second line.\n'
    else
      printf 'Read this when you are exercising the structure test.\n'
    fi
    if [ "$contents" = yes ] || [ "$wrap" = yes ]; then printf '\nContents: filler only.\n'; fi
  } > "$f"
  i=$(grep -c '' "$f")
  while [ "$i" -lt "$total" ]; do
    printf 'filler %s\n' "$i" >> "$f"
    i=$((i + 1))
  done
  printf '%s\n' "" "**Read \`references/${name}.md\` (in this skill's directory) before testing the thing**: ${gist}" >> "$FIX/$WD/SKILL.md"
  printf '%s.md\n' "$name" >> "$FIX/$REG/${WD#skills/}.txt"
}

run_test() {
  OUT="$(bash "$FIX/tests/skills/test-skill-references.sh" 2>&1)"
  RC=$?
}

expect_green() {  # expect_green <label>
  run_test
  if [ "$RC" -eq 0 ] && grep -q '^PASS' < <(printf '%s' "$OUT"); then
    echo "GREEN ok: $1"
  else
    echo "SELFTEST FAIL: control should be GREEN (rc=$RC): $1"
    printf '%s\n' "$OUT" | sed 's/^/     | /'
    fails=$((fails + 1))
  fi
}

expect_red() {  # expect_red <label> <tag(s) e.g. C3 or 'C1 C4'>
  local tags want t
  run_test
  tags="$(printf '%s\n' "$OUT" | grep -oE '^FAIL C[0-9]:' | sort -u | tr '\n' ' ')"
  want="$(for t in $2; do echo "FAIL $t:"; done | sort -u | tr '\n' ' ')"
  if [ "$RC" -eq 0 ]; then
    echo "SELFTEST FAIL: not caught (rc=0): $1"
    fails=$((fails + 1))
  elif [ "$tags" = "$want" ]; then
    echo "RED ok ($2): $1"
  else
    echo "SELFTEST FAIL: rig error, wanted exactly '$want' got '${tags:-none}': $1"
    printf '%s\n' "$OUT" | sed 's/^/     | /'
    fails=$((fails + 1))
  fi
}

setup() {  # setup <label>: stage or count a rig failure
  if ! stage; then
    echo "SELFTEST FAIL: fixture setup failed (rig broken): $1"
    fails=$((fails + 1))
    return 1
  fi
}

if setup baseline; then expect_green "baseline fixture"; fi

if setup M1; then
  rm -f "$FIX/skills/subagent-driven-development/references/breaker-trip.md"
  expect_red "M1 delete breaker-trip.md (dangling pointer)" C1
fi

if setup M2; then
  printf '# Orphan\n\nRead this when never.\n' > "$FIX/skills/subagent-driven-development/references/orphan.md"
  expect_red "M2 unreferenced (and so unregistered) references/orphan.md" "C2 C9"
fi

m3_strip() {  # strip every same-skill mention (leave ../<skill>/references alone), reset the registry
  rm -rf "$FIX/$WD/references"
  mkdir -p "$FIX/$WD/references"
  sed -E -i.bak 's#(^|[^/])references/[a-z0-9-]+\.md#\1REMOVED#g' "$FIX/$WD/SKILL.md"
  rm -f "$FIX/$WD/SKILL.md.bak"
  # other skills point into the folder that was just emptied: drop those too, or C1 fires with C3
  sed -E -i.bak "s#\.\./${WD#skills/}/references/[a-z0-9-]+\.md#REMOVED#g" "$FIX"/skills/*/SKILL.md
  rm -f "$FIX"/skills/*/SKILL.md.bak
  printf '# moved files for %s\n' "${WD#skills/}" > "$FIX/$REG/${WD#skills/}.txt"
}

if setup M3a; then
  m3_strip
  expect_red "M3 empty references dir, no same-skill pointers (vacuous pass)" C3
fi
if setup M3b; then
  add_entry good 10 no
  m3_strip
  expect_red "M3 stays C3-only when the skill already has a registered file + pointer" C3
fi

if setup M4; then
  printf '# Bad\n\nRead this when never.\n' > "$FIX/$WD/references/Bad_Name.md"
  printf '\nSee references/Bad_Name.md for nothing.\n' >> "$FIX/$WD/SKILL.md"
  expect_red "M4 references/Bad_Name.md (ill-formed name)" C4
fi

if setup M5; then
  printf '# X\n\nRead this when you test.\n' > "$FIX/$WD/references/x.md"
  printf '%s\n' "" "**Read \`references/x.md\` (in this skill's directory) before y**" >> "$FIX/$WD/SKILL.md"
  printf 'x.md\n' >> "$FIX/$REG/${WD#skills/}.txt"
  expect_red "M5 registry pointer with no gist" C5
fi

if setup M5b; then
  add_entry good 10 no "            ."
  expect_red "M5 gist of spaces" C5
fi
if setup M5c; then
  add_entry good 10 no "keep the rule that guards the thing well"
  expect_red "M5 gist without the closing period" C5
fi

if setup M6a; then
  printf 'ghost.md\n' >> "$FIX/$REG/${WD#skills/}.txt"
  expect_red "M6 registry entry whose file is missing" C6
fi
if setup M6b; then
  add_entry good 10 no
  printf 'Not a title\n\nRead this when you test.\n' > "$FIX/$WD/references/good.md"
  expect_red "M6 file with no '# Title' first line" C6
fi
if setup M6c; then
  add_entry good 10 no
  printf '# Good File\nRead this when you are exercising the structure test.\n' > "$FIX/$WD/references/good.md"
  expect_red "M6 no blank line after the title" C6
fi

if setup M6; then
  add_entry good 10 no
  printf '# Good File\n\nNothing useful here.\n' > "$FIX/$WD/references/good.md"
  expect_red "M6 registry file missing its 'Read this when' line" C6
fi

if setup M7a; then
  add_entry good 101 no
  expect_red "M7 registry file of 101 lines without Contents:" C7
fi
if setup M7b; then
  add_entry good 100 no
  expect_green "M7 control: exactly 100 lines needs no Contents:"
fi
if setup M7c; then
  add_entry good 101 yes
  expect_green "M7 control: 101 lines with Contents:"
fi

if setup M7d; then
  add_entry good 101 no "keep the rule that guards the thing well." yes
  expect_green "M7 control: wrapped 'Read this when' in a >100-line file, then Contents:"
fi
if setup M7e; then
  add_entry good 101 no "keep the rule that guards the thing well." yes
  sed -i.bak 's/^Contents: .*$/more prose/' "$FIX/$WD/references/good.md"
  rm -f "$FIX/$WD/references/good.md.bak"
  expect_red "M7 wrapped 'Read this when' but no Contents: after it" C7
fi

if setup M8a; then
  add_entry good 10 no
  printf 'See references/other.md for more.\n' >> "$FIX/$WD/references/good.md"
  expect_red "M8 registry file names same-skill references/other.md (not named by SKILL.md)" C8
fi
# M8c needs a grandfathered file its SKILL.md names; only subagent-driven-development has one.
WD=skills/subagent-driven-development
if setup M8c; then
  add_entry good 10 no
  printf 'See references/breaker-trip.md for more.\n' >> "$FIX/$WD/references/good.md"
  expect_green "M8 control: grandfathered same-skill file that SKILL.md itself names (one hop either way)"
fi
WD=skills/executing-plans
if setup M8e; then
  add_entry peer 10 no
  add_entry good 10 no
  printf 'See references/peer.md for more.\n' >> "$FIX/$WD/references/good.md"
  expect_red "M8 registered file names another registered file (moved-to-moved chain)" C8
fi
if setup M8d; then
  add_entry good 10 no
  printf "\n\`\`\`\nreferences/fenced-only.md\n\`\`\`\n" >> "$FIX/$WD/SKILL.md"
  printf 'See references/fenced-only.md for more.\n' >> "$FIX/$WD/references/good.md"
  expect_red "M8 same-skill file SKILL.md names only inside a fenced block" C8
fi
if setup M8b; then
  add_entry good 10 no
  printf 'See ../using-superpowers/references/codex-tools.md for more.\n' >> "$FIX/$WD/references/good.md"
  expect_green "M8 control: cross-skill pointer is not a chain"
fi

if setup M4b; then
  printf 'Bad_Name.md\n' >> "$FIX/$REG/${WD#skills/}.txt"
  expect_red "M4 ill-formed registry entry name" C4
fi
if setup M4c; then
  mkdir -p "$FIX/$WD/references/sub"
  expect_red "M4 subdirectory under references/" C4
fi
if setup M4d; then
  printf '# Hidden\n' > "$FIX/$WD/references/.hidden"
  expect_red "M4 dotfile under references/" C4
fi

if setup M1b; then
  printf '\nSee references/Missing_File.md for nothing.\n' >> "$FIX/$WD/SKILL.md"
  expect_red "M1 dangling pointer with an ill-formed name (also ill-formed)" "C1 C4"
fi
if setup M1c; then
  printf '\nSee references/missing_file.md for nothing.\n' >> "$FIX/$WD/SKILL.md"
  expect_red "M1 dangling pointer, lowercase underscore name" "C1 C4"
fi
if setup M1d; then
  printf '\nSee ../subagent-driven-development/references/gone.md for nothing.\n' >> "$FIX/skills/executing-plans/SKILL.md"
  expect_red "M1 dangling cross-skill pointer from a skill with no references/" C1
fi

if setup M10a; then
  printf '# New\n\nRead this when never.\n' > "$FIX/$WD/references/new-file.md"
  printf '\nSee references/new-file.md for nothing.\n' >> "$FIX/$WD/SKILL.md"
  expect_red "C9 unregistered, non-grandfathered references file" C9
fi
if setup M10b; then
  rm -f "$FIX/$REG/${WD#skills/}.txt"
  expect_red "C9 missing registry file" C9
fi
if setup M10c; then
  local_s=""
  for local_s in "${SKILLS[@]}"; do
    rm -rf "$FIX/skills/$local_s/references"
    sed -E -i.bak 's#(\.\./[a-z0-9-]+/)?references/[a-z0-9-]+\.md#REMOVED#g' "$FIX/skills/$local_s/SKILL.md"
    rm -f "$FIX/skills/$local_s/SKILL.md.bak"
  done
  printf 'x.md\n' >> "$FIX/$REG/${WD#skills/}.txt"
  expect_red "C9 zero skills checked while a registry lists a file (plus the missing file)" "C6 C9"
fi

if setup M9; then
  add_entry good 10 no
  sed -i.bak 's/$/\r/' "$FIX/$WD/SKILL.md" "$FIX/$WD/references/good.md" "$FIX/$REG/${WD#skills/}.txt"
  rm -f "$FIX/$WD/SKILL.md.bak" "$FIX/$WD/references/good.md.bak" "$FIX/$REG/${WD#skills/}.txt.bak"
  expect_green "M9 CRLF SKILL.md + registry + moved file"
fi

if [ "$fails" -eq 0 ]; then
  echo "SELFTEST OK: skill-references guard"
  exit 0
fi
echo "SELFTEST FAILED: $fails problem(s)"
exit 1
