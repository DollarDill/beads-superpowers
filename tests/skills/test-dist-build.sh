#!/usr/bin/env bash
# scripts/build-dist.sh writes the branch that Claude Code installs. Checked here
# on a throwaway clone: only what the plugin needs is on it, and nothing is pushed.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fails=0
ok() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: got '$2', want '$3'"; fi; }
g() { git -C "$T/r" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }

# The working tree as one commit, so that the test sees uncommitted changes too.
mkdir "$T/r" && git -C "$T/r" init -q -b main || exit 1
(cd "$ROOT" && git ls-files -z -co --exclude-standard | while IFS= read -r -d '' f; do
  if [ -e "$f" ]; then printf '%s\0' "$f"; fi; done | tar --null -T - -cf -) | tar -xf - -C "$T/r" || exit 1
g add -Af && g commit -qm one || exit 1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
build() { bash "$T/r/scripts/build-dist.sh" "$@" 2>&1; }

out="$(build)"; rc=$?
is "build exits 0" "$rc" 0
[ "$rc" = 0 ] || { echo "$out"; exit 1; }
files="$(g ls-tree -r --name-only dist)"

# Everything outside skills/ is named one by one. A new file there needs a decision.
is "files outside skills/" "$(grep -v '^skills/' <<< "$files" | LC_ALL=C sort)" "$(LC_ALL=C sort <<'L'
.agents/plugins/marketplace.json
.antigravity-plugin/plugin.json
.claude-plugin/marketplace.json
.claude-plugin/plugin.json
.codex-plugin/marketplace.json
.codex-plugin/plugin.json
.cursor-plugin/plugin.json
.devin-plugin/plugin.json
.hermes-plugin/__init__.py
.hermes-plugin/plugin.yaml
.kimi-plugin/plugin.json
.opencode/INSTALL.md
.opencode/plugins/beads-superpowers.js
.pi/extensions/superpowers.ts
GEMINI.md
LICENSE
README.md
gemini-extension.json
hooks/hooks-cursor.json
hooks/hooks.json
hooks/memory-text.awk
hooks/run-hook.cmd
hooks/session-start
package.json
L
)"
is "every tracked skill file ships" "$(grep '^skills/' <<< "$files")" "$(g ls-tree -r --name-only main skills)"
is "no eval or test folder inside a skill" "$(grep -Ei '^skills/.*/(evals|tests?|__tests__)/' <<< "$files")" ""
# The hook must keep its executable bit and its bytes.
is "hook is the same file, with the same mode" "$(g ls-tree dist hooks/session-start)" "$(g ls-tree main hooks/session-start)"
# A file that the hook reads and that does not ship would hide every memory, with no error.
mkdir -p "$T/d/bin" "$T/d/home" "$T/d/proj/.beads" && g archive dist | tar -xf - -C "$T/d"
printf '%s\n' '{' '  "lesson-a": "@type=x @salience=5 it is here"' '}' > "$T/d/bin/mem.json"
# shellcheck disable=SC2016  # the stand-in for bd expands these itself
printf '%s\n' '#!/bin/sh' 'case "$1" in memories) cat "${0%/*}/mem.json" ;; esac' > "$T/d/bin/bd"; chmod +x "$T/d/bin/bd"
got="$(cd "$T/d/proj" && env -u CLAUDE_PROJECT_DIR -u CURSOR_PROJECT_DIR PATH="$T/d/bin:/usr/bin:/bin" HOME="$T/d/home" XDG_RUNTIME_DIR="$T/d" \
  bash "$T/d/hooks/session-start" --emit-plain < /dev/null | grep -A1 '^### lesson-a')"
is "the shipped hook shows a plain memory" "$got" "### lesson-a
> it is here"
for d in hooks .claude-plugin .codex-plugin .cursor-plugin .devin-plugin .kimi-plugin .antigravity-plugin .hermes-plugin .opencode .pi .agents; do
  is "nothing in $d/ is left out" "$(g ls-tree -r --name-only dist "$d")" "$(g ls-tree -r --name-only main "$d")"
done
if grep -q 'https://github.com/DollarDill/beads-superpowers' <<< "$(g show dist:README.md)"; then ok "README names the source"; else bad "README names the source"; fi
is "README holds no relative link" "$(g show dist:README.md | grep -oE '\]\([^)]*\)' | grep -v '](https://')" ""

# The working tree, the index and the branch are untouched.
is "checkout is clean" "$(g status --porcelain)" ""
is "still on main" "$(g branch --show-current)" main

# A second build of the same files adds no commit. A change adds one, on top.
first="$(g rev-parse dist)"
build >/dev/null; is "same files, no new commit" "$(g rev-parse dist)" "$first"
echo '# more' >> "$T/r/hooks/session-start"; g commit -qam two
build >/dev/null; is "a change adds one commit on top" "$(g rev-parse dist^)" "$first"

# After a fresh clone, the history goes on from the remote's branch.
git clone -q "$T/r" "$T/c" && echo '# again' >> "$T/c/hooks/session-start" \
  && git -C "$T/c" -c commit.gpgsign=false commit -qam three && bash "$T/c/scripts/build-dist.sh" >/dev/null 2>&1
is "a fresh clone builds on origin/dist" "$(git -C "$T/c" rev-parse dist^ 2>/dev/null)" "$(g rev-parse dist)"

# Refusals: each leaves the branch where it was.
now="$(g rev-parse dist)"
refuse() { local label="$1" want="$2"; shift 2; out="$(build "$@")"; rc=$?
  if [ "$rc" != 0 ] && grep -q -- "$want" <<< "$out" && [ "$(g rev-parse dist)" = "$now" ]; then ok "$label"; else bad "$label: rc=$rc $out"; fi; }
refuse "an unknown commit" 'unknown commit' nope
g rm -q hooks/run-hook.cmd; g commit -qm gone; refuse "a listed file that is missing" 'missing: hooks/run-hook.cmd'
g revert --no-edit HEAD >/dev/null; ln -s /etc/hosts "$T/r/skills/link"; g add skills/link; g commit -qm link
refuse "a link inside skills/" 'not a plain file: skills/link'

# npx reads .claude/skills too, and leaves out a skill that is marked internal.
if awk 'NR>1 && /^---$/{exit} /^metadata:$/{m=1;next} m&&/^  internal: true$/{f=1} END{exit !f}' "$ROOT/.claude/skills/auditing-upstream-drift/SKILL.md"; then
  ok "the maintainer's skill is marked internal"; else bad "the maintainer's skill is marked internal"; fi
exit "$((fails > 0))"
