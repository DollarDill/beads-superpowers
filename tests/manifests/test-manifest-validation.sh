#!/usr/bin/env bash
# Deterministic manifest validation: every shipped manifest is valid JSON,
# has required keys, and version-keyed manifests match package.json. Also
# validates the two marketplace ROLES (.agents source manifest vs the
# versioned .codex/.claude distributables) and the Pi .ts extension
# (ADR-0018 best-effort bar: shipped native config must be CI-validated).
#
# MANIFEST_ROOT overrides the repo root so tests/manifests/selftest.sh can
# run this validator against a mutated fixture copy (guard-the-guards).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MANIFEST_ROOT="${MANIFEST_ROOT:-$ROOT}"
cd "$MANIFEST_ROOT" || exit
VER=$(jq -r .version package.json)
fail=0
valid_json() {
  if python3 -m json.tool < "$1" >/dev/null 2>&1; then
    echo "JSON OK: $1"
  else
    echo "BAD JSON: $1"; fail=1
  fi
}
ver_match() {
  local v; v=$(jq -r "$2" "$1")
  if [ "$v" = "$VER" ]; then
    echo "VER OK: $1"
  else
    echo "VER MISMATCH: $1 ($v != $VER)"; fail=1
  fi
}
jq_ok() {  # file, filter, label
  if jq -e "$2" "$1" >/dev/null 2>&1; then
    echo "ROLE OK: $3"
  else
    echo "ROLE FAIL: $3 ($1  $2)"; fail=1
  fi
}
# JSON validity: plugin manifests + all three marketplace manifests
for f in .claude-plugin/plugin.json .codex-plugin/plugin.json .cursor-plugin/plugin.json \
         hooks/hooks-cursor.json qwen-extension.json .grok-plugin/plugin.json .muse-plugin/plugin.json .kimi-plugin/plugin.json .devin-plugin/plugin.json .antigravity-plugin/plugin.json gemini-extension.json \
         .claude-plugin/marketplace.json .codex-plugin/marketplace.json .agents/plugins/marketplace.json; do
  if [ -f "$f" ]; then
    valid_json "$f"
  else
    echo "MISSING: $f"; fail=1
  fi
done
# Codex hook kill switch: Codex runs no SessionStart hook by design (matches
# upstream superpowers). "hooks": {} stops Codex auto-discovering the
# Claude-format hooks/hooks.json; absent, [] or a path re-enables it.
codex_ok=1
if ! jq -e '.hooks == {}' .codex-plugin/plugin.json >/dev/null 2>&1; then
  echo 'CODEX KILL SWITCH: .codex-plugin/plugin.json "hooks" must be exactly {} — absent, [] or a path makes Codex auto-discover the Claude-format hooks/hooks.json (see AGENTS.md, "Traps")'
  codex_ok=0; fail=1
fi
if [ ! -f hooks/hooks.json ]; then
  echo 'CODEX KILL SWITCH: hooks/hooks.json missing — the {} pin exists because this file is auto-discoverable (see AGENTS.md, "Traps")'
  codex_ok=0; fail=1
fi
[ "$codex_ok" = 1 ] && echo "codex kill switch OK"
ver_match .cursor-plugin/plugin.json '.version'
ver_match .kimi-plugin/plugin.json '.version'
ver_match .devin-plugin/plugin.json '.version'
ver_match .antigravity-plugin/plugin.json '.version'
# Antigravity native manifest: ships WITHOUT a logo (follow-up bead); the logo
# check is conditional so adding one later inherits the square-PNG rule.
if [ -f .antigravity-plugin/plugin.json ]; then
  if python3 -I - "$PWD" <<'PY'
import json, re, struct, sys
from pathlib import Path

root = Path(sys.argv[1])

def fail(message):
    raise SystemExit(f"antigravity FAIL: {message}")

m = json.loads((root / ".antigravity-plugin" / "plugin.json").read_text(encoding="utf-8"))
for field in ["name", "displayName", "description", "suggestedPrompts", "version",
              "author", "homepage", "repository", "license", "keywords", "category"]:
    if not m.get(field):
        fail(f"field {field!r} is missing or empty")
if m["name"] != "beads-superpowers":
    fail(f"name must be 'beads-superpowers', got {m['name']!r}")
if m["license"] != "MIT":
    fail("license must be MIT")
if m["category"] != "Developer Tools":
    fail("category must be 'Developer Tools'")
if len(m["description"]) > 160:
    fail(f"description is {len(m['description'])} characters; at most 160")
prompts = m["suggestedPrompts"]
if not isinstance(prompts, list) or not 1 <= len(prompts) <= 3:
    fail("suggestedPrompts must be a list of 1-3 prompts")
if not all(isinstance(p, str) and p.strip() for p in prompts):
    fail("suggestedPrompts entries must be non-empty strings")
claude = json.loads((root / ".claude-plugin" / "plugin.json").read_text(encoding="utf-8"))
if m["version"] != claude["version"]:
    fail("version != .claude-plugin version")
if m["author"] != claude["author"]:
    fail("author != .claude-plugin author")
if "logo" in m:
    logo = root / str(m["logo"])
    if not logo.is_file():
        fail(f"logo {m['logo']!r} does not exist")
    header = logo.read_bytes()[:24]
    if header[:8] != b"\x89PNG\r\n\x1a\n":
        fail("logo is not a PNG")
    w, h = struct.unpack(">II", header[16:24])
    if w != h or w < 128:
        fail(f"logo must be square and at least 128x128, got {w}x{h}")
skill = (root / "skills" / "using-superpowers" / "SKILL.md").read_text(encoding="utf-8")
fm = re.match(r"---\n(.*?)\n---\n", skill, re.DOTALL)
d = fm and re.search(r"^description:(.*)$", fm.group(1), re.MULTILINE)
if not d or "Use when starting any conversation" not in d.group(1):
    fail("using-superpowers description lost 'Use when starting any conversation'")
for stray in ["plugin.json", "hooks.json", "rules"]:
    if (root / stray).exists():
        if stray == "plugin.json":
            fail("root plugin.json must not exist — Antigravity reads it, and Codex would prefer it over .codex-plugin/plugin.json and bypass the hooks {} kill switch")
        else:
            fail(f"root {stray} must not exist")
PY
  then
    echo "antigravity manifest OK"
  else
    fail=1
  fi
fi
ver_match gemini-extension.json '.version'
ver_match qwen-extension.json '.version'
ver_match .grok-plugin/plugin.json '.version'
ver_match .muse-plugin/plugin.json '.version'
# Qwen would else load the Gemini file, with Gemini's tool names. QWEN.md does not
# exist, on purpose: with no name here, Qwen loads AGENTS.md, our contributor guide.
[ ! -e QWEN.md ] || { echo "QWEN.md must not exist: the hook already gives Qwen the first skill"; fail=1; }
jq_ok qwen-extension.json '.contextFileName == "QWEN.md" and .skills == "skills" and .hooks == "hooks/hooks.json"' "Qwen loads the skills and the hook, and no Gemini text"
# Grok shows no session hook output to its model, so it runs none.
jq_ok .grok-plugin/plugin.json '.hooks == {} and .skills == "./skills/"' "Grok loads the skills and no hook"
# Muse looks "bash" up on PATH, which can hold a folder of the user's project.
# /bin/sh and our launcher do not.
jq_ok .muse-plugin/plugin.json '.capabilities.hooks | all(.event == "SessionStart") and (map(.command) == [["/bin/sh","hooks/run-hook.cmd","session-start","--memories-follow"],["/bin/sh","hooks/session-start-memories"]])' "Muse starts both hooks through the safe launcher"
# Muse installs no plugin that has two hooks on one file. It runs hooks in the order of their ids.
jq_ok .muse-plugin/plugin.json '.capabilities.hooks | (map(.command[1]) | length == (unique | length)) and (map(.id) == ["session-start","session-start-memories"])' "no two Muse hooks share a file, and the first skill comes first"
# That second file only calls the launcher, which holds the rules on PATH.
# shellcheck disable=SC2016 # matched literally
if [ "$(grep -v '^#' hooks/session-start-memories 2>/dev/null)" = 'exec /bin/sh "${0%/*}/run-hook.cmd" session-start --memories' ]; then echo "muse memory launcher OK"; else
  echo "hooks/session-start-memories must only call hooks/run-hook.cmd"; fail=1
fi
# Muse loads only the skills that the manifest names.
muse_want=$(for f in skills/*/SKILL.md; do n=${f%/SKILL.md}; echo "${n#skills/} $f"; done | LC_ALL=C sort)
muse_have=$(jq -r '.capabilities.skills[] | "\(.id) \(.path)"' .muse-plugin/plugin.json | LC_ALL=C sort)
if [ "$muse_want" = "$muse_have" ]; then echo "muse skill list OK"; else
  echo "MUSE SKILLS: .muse-plugin/plugin.json must name each folder in skills/"; diff <(echo "$muse_want") <(echo "$muse_have"); fail=1
fi
jq -e '.skills=="./skills/"' .cursor-plugin/plugin.json >/dev/null && echo "cursor skills OK" || fail=1
jq -e '.sessionStart.skill=="using-superpowers"' .kimi-plugin/plugin.json >/dev/null && echo "kimi sessionStart OK" || fail=1

# Marketplace ROLE distinction — the two files are NOT interchangeable:
#   .agents/plugins/marketplace.json = version-LESS Codex marketplace SOURCE
#     manifest (url-typed source + policy; without it Codex marketplace sources
#     find zero installable plugins).
#   .codex-plugin/marketplace.json  = versioned distributable mirroring
#     .claude-plugin (owner + author + "./" source). Catches accidental
#     convergence (e.g. a version added to the source, or the files swapped).
jq_ok .agents/plugins/marketplace.json '.plugins[0] | has("version") | not' "agents marketplace is version-less"
jq_ok .agents/plugins/marketplace.json '.interface.displayName=="beads-superpowers"' "agents marketplace has interface.displayName"
jq_ok .agents/plugins/marketplace.json '.plugins[0].source.source=="url"' "agents marketplace source is url-typed"
jq_ok .agents/plugins/marketplace.json '.plugins[0].name=="beads-superpowers"' "agents marketplace plugin name"
#   .claude-plugin/marketplace.json = what Claude Code reads. It installs the dist
#     branch, which holds only what the plugin needs (scripts/build-dist.sh).
jq_ok .claude-plugin/marketplace.json '.plugins[0].source=={"source":"url","url":"https://github.com/DollarDill/beads-superpowers.git","ref":"dist"}' "claude marketplace installs the dist branch"
jq_ok .codex-plugin/marketplace.json '.plugins[0] | has("version")' "codex marketplace is versioned"
jq_ok .codex-plugin/marketplace.json '.plugins[0].source=="./"' "codex marketplace source is ./"
jq_ok .codex-plugin/marketplace.json '.owner.name != null' "codex marketplace has owner"
jq_ok .codex-plugin/marketplace.json '.plugins[0].name=="beads-superpowers"' "codex marketplace plugin name"
ver_match .codex-plugin/marketplace.json '.plugins[0].version'
ver_match .claude-plugin/marketplace.json '.plugins[0].version'

# Referenced-path resolution (catches runtime breakage that JSON validation misses)
need() {
  if [ -e "$1" ]; then
    echo "PATH OK: $1"
  else
    echo "MISSING REF: $1"; fail=1
  fi
}
# .kimi-plugin sessionStart.skill must map to a real skill dir
need "skills/$(jq -r .sessionStart.skill .kimi-plugin/plugin.json)/SKILL.md"
# hooks-cursor.json: the command names run-hook.cmd through ${CURSOR_PLUGIN_ROOT},
# like hooks.json's ${CLAUDE_PLUGIN_ROOT}, never a relative path: Cursor may run
# it with the workspace as cwd, which would execute the project's own file. The
# prefix resolves to the plugin root, so the target must exist here.
# shellcheck disable=SC2016 # ${CURSOR_PLUGIN_ROOT} is matched literally
cursor_pfx='"${CURSOR_PLUGIN_ROOT}/'
cursor_cmd=$(jq -r '.hooks.sessionStart[0].command' hooks/hooks-cursor.json)
case "$cursor_cmd" in
  "$cursor_pfx"*)
    cursor_target=${cursor_cmd#"$cursor_pfx"}
    cursor_target=${cursor_target%%\"*}
    echo "cursor hook command anchored at \${CURSOR_PLUGIN_ROOT}: $cursor_cmd"
    need "$cursor_target" ;;
  *)
    echo "cursor hook command is relative or not anchored at \${CURSOR_PLUGIN_ROOT}: $cursor_cmd"; fail=1 ;;
esac
# gemini-extension.json contextFileName must resolve
need "$(jq -r .contextFileName gemini-extension.json)"

# Pi extension (.ts) — ADR-0018 best-effort bar. Pi is the only best-effort
# harness whose shipped artifact is a .ts file, not a JSON manifest, so it gets
# structural validation instead: it exports an extension, references its
# bootstrap skill, and that skill resolves on disk.
# NOTE: intentionally no syntax parse. `node --check` does NOT validate
# type-stripped .ts — it returns 0 even on stray-paren / missing-initializer
# garbage (verified 2026-07-19), so it would be a blind green check; the repo
# ships no TS toolchain (ADR-0018 §Pi) to do a real parse.
PI=".pi/extensions/superpowers.ts"
if [ -f "$PI" ]; then
  echo "PATH OK: $PI"
  if grep -q 'export default' "$PI"; then
    echo "pi export default OK"
  else
    echo "pi MISSING export default: $PI"; fail=1
  fi
  if grep -q 'using-superpowers' "$PI"; then
    echo "pi bootstrap-skill ref OK"
  else
    echo "pi MISSING bootstrap skill ref: $PI"; fail=1
  fi
  # the extension resolves the bootstrap skill at runtime — it must exist
  need "skills/using-superpowers/SKILL.md"
else
  echo "MISSING: $PI"; fail=1
fi

# Hermes plugin (.yaml) — ADR-0018 best-effort bar. Hermes is the only harness
# whose shipped manifest is YAML, not JSON, so it gets structural validation
# instead of valid_json/ver_match (both jq/python-json; python3 has no stdlib
# YAML and PyYAML is not guaranteed).
# NOTE: pre-commit's `check-yaml` hook already PARSES this file on every commit,
# so real YAML validation is covered elsewhere. The checks below deliberately
# cover only what parsing cannot: key presence, the version match, and the
# prose[] ordering edge.
# Path is RELATIVE (like $PI above) because this script cd's to $MANIFEST_ROOT.
HERMES_YAML=".hermes-plugin/plugin.yaml"
if [ -f "$HERMES_YAML" ]; then
  echo "PATH OK: $HERMES_YAML"
  for key in name version description provides_hooks; do
    if grep -q "^${key}:" "$HERMES_YAML"; then
      echo "hermes ${key}: OK"
    else
      echo "hermes MISSING KEY ${key}: $HERMES_YAML"; fail=1
    fi
  done
  if grep -q 'pre_llm_call' "$HERMES_YAML"; then
    echo "hermes pre_llm_call OK"
  else
    echo "hermes MISSING pre_llm_call: $HERMES_YAML"; fail=1
  fi

  # --- prose[] mechanism guard ---
  # bump-version.sh reads this file with `grep -F -m1 "version: "` and writes it
  # back with a first-occurrence awk substitution. A mis-match does NOT error —
  # it writes the version into the WRONG line and leaves the real one stale.
  # ONE check covers it: the first `version: ` line must BE the top-level key.
  # A "no 'version: ' above the match" check was written and DELETED as
  # tautological — the first match is by definition the first line containing
  # the substring, so nothing above it can contain it and the check could never
  # fail (caught by running the mutation, 2026-08-16). Do not reinstate it.
  hv_line=$(grep -n -F -m1 'version: ' "$HERMES_YAML" | cut -d: -f1)
  if [ -z "$hv_line" ]; then
    echo "hermes NO 'version: ' LINE: $HERMES_YAML"; fail=1
  else
    if [ "$(sed -n "${hv_line}p" "$HERMES_YAML" | cut -d: -f1)" = "version" ]; then
      echo "hermes prose-edge OK: first 'version: ' line is the top-level key"
    else
      echo "hermes PROSE-EDGE: first 'version: ' match is not the top-level key"; fail=1
    fi
    hv=$(grep -F -m1 'version: ' "$HERMES_YAML" | sed 's/.*version: *//')
    if [ "$hv" = "$VER" ]; then
      echo "VER OK: $HERMES_YAML"
    else
      echo "VER MISMATCH: $HERMES_YAML ($hv != $VER)"; fail=1
    fi
  fi
else
  echo "MISSING: $HERMES_YAML"; fail=1
fi

exit $fail
