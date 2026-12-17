#!/usr/bin/env bash
# test-installer-migration-snippets.sh — the two commands in docs/en/getting-started.md's
# "Moving off the scripted installer" section, extracted verbatim from the doc and run
# against fixtures. Users run them on their own machines, so they are pinned here:
#   list-ours        — read-only: marks each candidate skill dir ours / not ours
#   settings-cleanup — backup-first: removes only our hook entries from settings.json
# Every fixture HOME has a space in its path (paths must be quoted).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DOC="${MIGRATION_DOC:-$ROOT/docs/en/getting-started.md}"   # override: run against a mutated copy
fail=0
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
report() { if [ "$2" = 0 ]; then echo "PASS: $1"; else echo "FAIL: $1${3:+ — $3}"; fail=1; fi; }

# extract <name> <out>: the single fenced block between the snippet's markers.
extract() {
  awk -v begin_m="<!-- migration-snippet:$1 -->" -v end_m="<!-- /migration-snippet:$1 -->" '
    $0 == begin_m { on = 1; next }
    $0 == end_m { on = 0; next }
    on && /^```/ { next }
    on { print }' "$DOC" > "$2"
}
count_markers() { grep -cFx -- "<!-- migration-snippet:$1 -->" "$DOC" 2>/dev/null; }

n_list=$(count_markers list-ours); n_set=$(count_markers settings-cleanup)
if [ "$n_list" = 1 ] && [ "$n_set" = 1 ]; then report "snippets_present" 0; else
  report "snippets_present" 1 "list-ours markers=$n_list settings-cleanup markers=$n_set (want 1 each)"
  echo "FAIL: cannot run the snippet assertions without both snippets"; exit 1
fi
extract list-ours "$T/list.sh"
extract settings-cleanup "$T/settings.sh"
MARKER='beads-superpowers|\bbd (create|close|ready|prime|show|remember)'
if grep -qF -- "$MARKER" "$T/list.sh"; then report "list_uses_spec_marker" 0; else report "list_uses_spec_marker" 1 "the listing must test SKILL.md with exactly: $MARKER"; fi

# --- settings-cleanup -------------------------------------------------------
new_home() { local h="$T/$1/home dir"; mkdir -p "$h/.claude"; printf '%s' "$h"; }
run_settings() { (cd "$T" && HOME="$1" bash "$T/settings.sh") > "$T/out.txt" 2>&1; }
backups() { find "$1/.claude" -maxdepth 1 -name 'settings.json.bak-*' | wc -l | tr -d ' '; }

H1=$(new_home s1)
cat > "$H1/.claude/settings.json" <<'JSON'
{
  "model": "opus",
  "hooks": {
    "SessionStart": [
      {"matcher": "startup", "hooks": [
        {"type": "command", "command": "/bin/bash /x/.claude/hooks/beads-superpowers-session-start.sh"},
        {"type": "command", "command": "echo theirs"}
      ]},
      {"hooks": [{"type": "command", "command": "echo second-group"}]}
    ],
    "UserPromptSubmit": [
      {"hooks": [{"type": "command", "command": "bash /x/.claude/hooks/beads-superpowers-reminder.sh"}]}
    ],
    "PreToolUse": [
      {"matcher": "Bash", "hooks": [{"type": "command", "command": "echo pre"}]}
    ]
  }
}
JSON
chmod 600 "$H1/.claude/settings.json"   # a real settings.json can hold env secrets
cp -f "$H1/.claude/settings.json" "$T/s1-orig.json"
run_settings "$H1"; rc=$?
python3 -I - "$T/s1-orig.json" "$H1/.claude/settings.json" <<'PY' > "$T/s1-check.txt" 2>&1
import json, sys
old = json.load(open(sys.argv[1])); new = json.load(open(sys.argv[2]))
errs = []
def cmds(d):
    for ev, groups in d.get("hooks", {}).items():
        for g in groups:
            for h in g.get("hooks", []):
                yield ev, h.get("command", "")
if any("beads-superpowers-" in c for _, c in cmds(new)):
    errs.append("a beads-superpowers command survived")
ss = new.get("hooks", {}).get("SessionStart", [])
if not (ss and ss[0].get("matcher") == "startup" and [h["command"] for h in ss[0]["hooks"]] == ["echo theirs"]):
    errs.append("foreign hook in our matcher group not kept as the group's only hook: %r" % (ss[:1],))
if ss[1:] != old["hooks"]["SessionStart"][1:]:
    errs.append("second SessionStart group changed")
if new["hooks"].get("PreToolUse") != old["hooks"]["PreToolUse"]:
    errs.append("PreToolUse changed")
if new.get("model") != "opus":
    errs.append("top-level key changed")
if "UserPromptSubmit" in new["hooks"]:
    errs.append("emptied UserPromptSubmit not removed")
print("; ".join(errs) if errs else "ok")
PY
if [ "$rc" = 0 ] && [ "$(cat "$T/s1-check.txt")" = ok ]; then report "settings_removes_ours" 0; else report "settings_removes_ours" 1 "rc=$rc check=$(cat "$T/s1-check.txt") out=$(head -c 300 "$T/out.txt")"; fi
b=$(find "$H1/.claude" -maxdepth 1 -name 'settings.json.bak-*' | head -n 1)
if [ "$(backups "$H1")" = 1 ] && cmp -s "$b" "$T/s1-orig.json"; then report "settings_backup_is_original" 0; else report "settings_backup_is_original" 1 "backups=$(backups "$H1")"; fi
mode_of() { python3 -I -c 'import os,sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o777))' "$1"; }
bm=$( [ -n "$b" ] && mode_of "$b"); fm=$(mode_of "$H1/.claude/settings.json")
if [ "$bm" = 0o600 ] && [ "$fm" = 0o600 ]; then report "settings_backup_keeps_private_mode" 0; else report "settings_backup_keeps_private_mode" 1 "backup=$bm settings=$fm (want 0o600 for both: a backup of a private settings.json must not be world-readable)"; fi
left=$(find "$H1/.claude" -maxdepth 1 -name '*.tmp-*' | wc -l | tr -d ' ')
if [ "$left" = 0 ]; then report "settings_leaves_no_temp_file" 0; else report "settings_leaves_no_temp_file" 1 "$left temp file(s) left in ~/.claude"; fi

H2=$(new_home s2)
printf '{"model": "opus"}\n' > "$H2/.claude/settings.json"; cp -f "$H2/.claude/settings.json" "$T/s2-orig.json"
run_settings "$H2"; rc=$?
if [ "$rc" = 0 ] && grep -q 'nothing to remove' "$T/out.txt" && cmp -s "$H2/.claude/settings.json" "$T/s2-orig.json" && [ "$(backups "$H2")" = 0 ]; then
  report "settings_noop_when_clean" 0; else report "settings_noop_when_clean" 1 "rc=$rc backups=$(backups "$H2") out=$(head -c 200 "$T/out.txt")"; fi

H3=$(new_home s3)
printf '{bad' > "$H3/.claude/settings.json"; cp -f "$H3/.claude/settings.json" "$T/s3-orig.json"
run_settings "$H3"; rc=$?
if [ "$rc" != 0 ] && cmp -s "$H3/.claude/settings.json" "$T/s3-orig.json" && [ "$(backups "$H3")" = 0 ]; then
  report "settings_refuses_invalid_json" 0; else report "settings_refuses_invalid_json" 1 "rc=$rc backups=$(backups "$H3")"; fi

# --- list-ours --------------------------------------------------------------
# Every skill name in KNOWN_SKILLS or LEGACY_SKILLS of any released install.sh
# (v0.4.1-v0.16.0; derived 2026-12-16 with git show <tag>:install.sh). The script is
# gone, so this recorded list is the ground truth the listing must cover.
RELEASED_NAMES="auditing-upstream-drift brainstorming dispatching-parallel-agents document-release
executing-plans finishing-a-development-branch getting-up-to-speed memory-curator project-init
receiving-code-review requesting-code-review research-driven-development session-handoff setup
stress-test subagent-driven-development systematic-debugging test-driven-development tracking-with-beads
using-git-worktrees using-superpowers verification-before-completion write-documentation writing-plans
writing-skills"
missing=""
for nm in $RELEASED_NAMES; do grep -Eq "(^|[[:space:]])$nm([[:space:]]|;|\\|$)" "$T/list.sh" || missing="$missing $nm"; done
if [ -z "$missing" ]; then report "list_covers_every_released_name" 0; else report "list_covers_every_released_name" 1 "missing:$missing"; fi
H4="$T/l1/home dir"
mkdir -p "$H4/.claude/skills/setup" "$H4/.claude/skills/brainstorming" "$H4/.claude/skills/writing-plans" "$H4/.codex/skills/stress-test" "$T/l1/checkout/using-superpowers"
# shellcheck disable=SC2016  # backticks are literal markdown code-format markers, not expansions
printf -- '---\nname: brainstorming\n---\nFile it with `bd create`.\n' > "$H4/.claude/skills/brainstorming/SKILL.md"
printf -- '---\nname: writing-plans\n---\nWrite the plan.\n' > "$H4/.claude/skills/writing-plans/SKILL.md"
printf -- '---\nname: setup\n---\nRegisters the beads-superpowers hooks.\n' > "$H4/.claude/skills/setup/SKILL.md"
printf -- '---\nname: systematic-debugging\n---\nRun bd ready first.\n' > "$T/l1/checkout/using-superpowers/SKILL.md"
ln -s "$T/l1/checkout/using-superpowers" "$H4/.claude/skills/systematic-debugging"
printf 'note\n' > "$H4/.codex/skills/stress-test/README.md"
snap() { (cd "$T/l1" && find . \( -type f -o -type l \) -print | LC_ALL=C sort | while IFS= read -r f; do printf '%s ' "$f"; if [ -L "$f" ]; then readlink "$f"; else cksum < "$f"; fi; done); }
snap > "$T/l1-before.txt"
(cd "$T" && HOME="$H4" bash "$T/list.sh") > "$T/list-out.txt" 2>&1; rc=$?
line_for() { grep -F -- "$1" "$T/list-out.txt" | head -n 1; }
ok=1; why=""
case "$(line_for "/.claude/skills/brainstorming")" in "ours "*|"ours	"*) ;; *) ok=0; why="$why brainstorming not 'ours';" ;; esac
case "$(line_for "/.claude/skills/setup")" in "ours "*) ;; *) ok=0; why="$why setup (pre-0.9 skill that re-registers hooks) not 'ours';" ;; esac
case "$(line_for "/.claude/skills/writing-plans")" in "not ours"*) ;; *) ok=0; why="$why writing-plans not 'not ours';" ;; esac
case "$(line_for "/.claude/skills/systematic-debugging")" in "ours (symlink: remove the link only)"*) ;; *) ok=0; why="$why symlink not reported as a link;" ;; esac
case "$(line_for "/.codex/skills/stress-test")" in "not ours"*) ;; *) ok=0; why="$why dir without SKILL.md not 'not ours';" ;; esac
if [ "$rc" = 0 ] && [ "$ok" = 1 ]; then report "list_marks_ours" 0; else report "list_marks_ours" 1 "rc=$rc$why out=$(head -c 400 "$T/list-out.txt")"; fi
snap > "$T/l1-after.txt"
if cmp -s "$T/l1-before.txt" "$T/l1-after.txt"; then report "list_deletes_nothing" 0; else report "list_deletes_nothing" 1 "fixture tree changed"; fi

exit $fail
