#!/usr/bin/env bash
# Guard-the-guards for test-manifest-validation.sh. Stage a clean fixture copy
# of every manifest the validator touches, confirm it PASSES clean, then apply
# one mutation per NEW check and confirm the validator FAILS each time. A check
# that can never fail is a blind green check (ADR-0025).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TEST="$ROOT/tests/manifests/test-manifest-validation.sh"
fails=0

FILES=(
  package.json
  .claude-plugin/plugin.json .claude-plugin/marketplace.json
  .codex-plugin/plugin.json  .codex-plugin/marketplace.json
  .cursor-plugin/plugin.json
  .kimi-plugin/plugin.json
  .devin-plugin/plugin.json
  .antigravity-plugin/plugin.json
  .hermes-plugin/plugin.yaml
  gemini-extension.json GEMINI.md qwen-extension.json
  .grok-plugin/plugin.json .muse-plugin/plugin.json
  .agents/plugins/marketplace.json
  hooks/hooks.json hooks/hooks-cursor.json hooks/run-hook.cmd hooks/run-hook-unix.sh hooks/session-start-memories
  skills
  .pi/extensions/superpowers.ts
)

FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT
# Re-stage a pristine fixture (fresh temp dir) before each mutation.
stage() {
  rm -rf "$FIX"; FIX="$(mktemp -d)"
  ( cd "$ROOT" && tar -cf - "${FILES[@]}" ) | tar -xf - -C "$FIX"
}
expect_pass() {  # label
  if MANIFEST_ROOT="$FIX" bash "$TEST" >/dev/null 2>&1; then
    echo "OK   clean fixture passes: $1"
  else
    echo "SELFTEST FAIL: clean fixture should pass but failed: $1"; fails=1
  fi
}
expect_fail() {  # label
  if MANIFEST_ROOT="$FIX" bash "$TEST" >/dev/null 2>&1; then
    echo "SELFTEST FAIL: mutation NOT caught: $1"; fails=1
  else
    echo "OK   mutation caught: $1"
  fi
}
jq_set() {  # file, filter
  jq "$2" "$1" > "$1.tmp" && mv -f "$1.tmp" "$1"
}

# Baseline: the validator must pass on a clean copy.
stage; expect_pass "baseline"

# M1 — bad JSON in a marketplace manifest -> JSON-validation loop.
stage; printf '\n{bad' >> "$FIX/.agents/plugins/marketplace.json"
expect_fail "M1 bad JSON in .agents marketplace"

# A new skill that Muse is not told about, an unsafe Muse hook, a Grok hook, and Qwen with Gemini's text.
stage; mkdir -p "$FIX/skills/brand-new"; echo x > "$FIX/skills/brand-new/SKILL.md"; expect_fail "a skill missing from the Muse list"
stage; jq_set "$FIX/.muse-plugin/plugin.json" '.capabilities.hooks[0].command=["bash","hooks/session-start"]'; expect_fail "Muse hook without the launcher"
stage; jq_set "$FIX/.muse-plugin/plugin.json" '.capabilities.hooks[1].command=["/bin/sh","hooks/run-hook.cmd","session-start","--memories"]'; expect_fail "two Muse hooks on one file"
stage; echo 'bd memories' >> "$FIX/hooks/session-start-memories"; expect_fail "a Muse memory hook that does more than call the launcher"
stage; jq_set "$FIX/.grok-plugin/plugin.json" 'del(.hooks)'; expect_fail "Grok without the empty hooks"
stage; jq_set "$FIX/qwen-extension.json" '.contextFileName="GEMINI.md"'; expect_fail "Qwen with the Gemini text"

# M2 — .codex marketplace version drift -> ver_match.
stage; jq_set "$FIX/.codex-plugin/marketplace.json" '.plugins[0].version="9.9.9"'
expect_fail "M2 .codex marketplace version drift"

# M3 — .agents source manifest given a version -> role: must be version-less.
stage; jq_set "$FIX/.agents/plugins/marketplace.json" '.plugins[0].version="0.14.0"'
expect_fail "M3 .agents marketplace given a version"

# M4 — .pi extension loses its export default -> structural grep.
stage; sed -i.bak 's/export default //' "$FIX/.pi/extensions/superpowers.ts" && rm -f "$FIX/.pi/extensions/superpowers.ts.bak"
expect_fail "M4 .pi missing export default"

# M5 — Cursor hook command reverts to a cwd-relative path -> plugin-root anchor.
stage; jq_set "$FIX/hooks/hooks-cursor.json" '.hooks.sessionStart[0].command="./hooks/run-hook.cmd session-start"'
expect_fail "M5 cursor hook command relative to the cwd"

# M6 — anchored, but the target does not exist -> need.
stage; rm -f "$FIX/hooks/run-hook.cmd"
expect_fail "M6 cursor hook command target missing"

# M7 — Antigravity logo present but not a PNG -> conditional logo check.
stage; printf 'x' > "$FIX/logo.png"; jq_set "$FIX/.antigravity-plugin/plugin.json" '.logo="logo.png"'
expect_fail "M7 antigravity logo is not a square PNG"

# M8 — Antigravity description over 160 characters -> description bound.
stage; jq_set "$FIX/.antigravity-plugin/plugin.json" '.description=("x" * 161)'
expect_fail "M8 antigravity description over 160 chars"

# M9 — stray root plugin.json -> agy would read it instead of the manifest, and
# Codex would prefer it over .codex-plugin/plugin.json (bypassing the hooks {} pin).
stage; printf '{}' > "$FIX/plugin.json"
expect_fail "M9 stray root plugin.json (Antigravity and Codex would read it)"

# M10-M13 — the Codex hook kill switch: .codex-plugin/plugin.json "hooks" must be
# exactly {}. Absent, [] or a path makes Codex auto-discover hooks/hooks.json.
stage; jq_set "$FIX/.codex-plugin/plugin.json" 'del(.hooks)'
expect_fail "M10 codex hooks field removed (auto-discovery fallback)"

stage; jq_set "$FIX/.codex-plugin/plugin.json" '.hooks=[]'
expect_fail "M11 codex hooks []"

stage; jq_set "$FIX/.codex-plugin/plugin.json" '.hooks="./hooks/hooks.json"'
expect_fail "M12 codex hooks pointed at the Claude hooks file"

stage; rm -f "$FIX/hooks/hooks.json"
expect_fail "M13 hooks/hooks.json missing"

# M14: the marketplace goes back to the whole repository.
stage; jq_set "$FIX/.claude-plugin/marketplace.json" '.plugins[0].source="./"'
expect_fail "M14 claude marketplace installs the whole repository"

exit $fails
