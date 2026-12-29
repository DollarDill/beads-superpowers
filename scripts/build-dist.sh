#!/usr/bin/env bash
# build-dist.sh [commit]: write the branch that Claude Code installs.
#
# .claude-plugin/marketplace.json points at the branch `dist`. It holds the files
# listed here, taken from <commit> (default: HEAD), and a short README. All else
# (evals, tests, docs) stays out until someone adds it to the list.
# tests/skills/test-dist-build.sh checks the result.
#
# It commits to the local branch only. It never pushes, and it does not touch the
# working tree or the index. When the files did not change, it adds no commit.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
BRANCH=dist
SHIP=(
  skills LICENSE GEMINI.md gemini-extension.json index.js package.json qwen-extension.json
  .agents/plugins/marketplace.json .antigravity-plugin/plugin.json
  .claude-plugin/marketplace.json .claude-plugin/plugin.json
  .codex-plugin/marketplace.json .codex-plugin/plugin.json
  .cursor-plugin/plugin.json .devin-plugin/plugin.json
  .grok-plugin/plugin.json .hermes-plugin/__init__.py .hermes-plugin/plugin.yaml
  .kimi-plugin/plugin.json .muse-plugin/plugin.json
  .opencode/INSTALL.md .opencode/plugins/beads-superpowers.js
  .pi/extensions/superpowers.ts
  hooks/hooks-cursor.json hooks/hooks.json hooks/run-hook.cmd hooks/run-hook-unix.sh hooks/session-start
  hooks/memory-text.awk hooks/session-start-memories
)
die() { echo "build-dist: $*" >&2; exit 1; }

REF="${1:-HEAD}"
SHA="$(git rev-parse --verify -q --end-of-options "$REF^{commit}")" || die "unknown commit: $REF"
VERSION="$(git show "$SHA:package.json" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["version"])')"

for p in "${SHIP[@]}"; do
  [ -n "$(git ls-tree "$SHA" -- "$p")" ] || die "missing: $p"
done
GIT_LITERAL_PATHSPECS=1; export GIT_LITERAL_PATHSPECS
odd="$(git ls-tree -r "$SHA" -- "${SHIP[@]}" | grep -vE '^100(644|755) ' | cut -f2 || true)"
[ -z "$odd" ] || die "not a plain file: $odd"

README="$(git hash-object -w --stdin <<EOF
# beads-superpowers

This branch holds only the files that the plugin needs. A script writes it at each release, so do not edit it.

- [What the plugin does](https://github.com/DollarDill/beads-superpowers#readme)
- [How to install it](https://github.com/DollarDill/beads-superpowers/blob/main/INSTALL.md)
- [How to contribute](https://github.com/DollarDill/beads-superpowers/blob/main/CONTRIBUTING.md)
EOF
)"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export GIT_INDEX_FILE="$TMP/index"
git ls-tree -r -z "$SHA" -- "${SHIP[@]}" | git update-index -z --index-info
git update-index --add --cacheinfo "100644,$README,README.md"
TREE="$(git write-tree)"

PARENT="$(git rev-parse --verify -q "refs/heads/$BRANCH" || git rev-parse --verify -q "refs/remotes/origin/$BRANCH" || true)"
COUNT="$(git ls-tree -r --name-only "$TREE" | wc -l | tr -d ' ')"
if [ -n "$PARENT" ] && [ "$(git rev-parse "$PARENT^{tree}")" = "$TREE" ]; then
  git update-ref "refs/heads/$BRANCH" "$PARENT"
  echo "build-dist: $BRANCH already holds these $COUNT files"
  exit 0
fi
NEW="$(git commit-tree "$TREE" ${PARENT:+-p "$PARENT"} -m "v$VERSION" -m "Built from ${SHA}.")"
git update-ref "refs/heads/$BRANCH" "$NEW"
echo "build-dist: $BRANCH holds $COUNT files of v$VERSION. Nothing is pushed."
