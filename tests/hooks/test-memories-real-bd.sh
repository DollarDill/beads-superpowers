#!/usr/bin/env bash
# test-memories-real-bd.sh: the memories of a real bd reach a session, whole and fast.
# It runs the two commands of hooks/hooks.json at the same time, as Claude Code does, in a
# project of its own in a temporary folder. The other memory tests use a fake bd: this one
# finds a change in what bd prints, or in how long its reads wait for each other.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
command -v bd >/dev/null 2>&1 || { echo "SKIP: bd not installed, and this test needs the real one"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "SKIP: python3 not installed, and it runs the cases"; exit 0; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/ws" "$TMP/home" "$TMP/run"

# No setting of this computer reaches bd, so it can never open the database of a real project.
for v in $(env | sed -nE 's/^((BEADS|BD)_[A-Z0-9_]*)=.*/\1/p'); do unset "$v"; done
unset CURSOR_PLUGIN_ROOT COPILOT_CLI MUSE_PLUGIN_ROOT
export HOME="$TMP/home" XDG_RUNTIME_DIR="$TMP/run" BD_NON_INTERACTIVE=1

cat > "$TMP/cases.py" <<'PY'
import json, os, pathlib, subprocess, sys, time
root = pathlib.Path(sys.argv[1]); ws = pathlib.Path(sys.argv[2]) / "ws"
LIMIT = 3.0  # seconds, for both hooks together
env = {**os.environ, "CLAUDE_PLUGIN_ROOT": str(root), "CLAUDE_PROJECT_DIR": str(ws)}
commands = [h["command"] for h in json.loads((root / "hooks/hooks.json").read_text())["hooks"]["SessionStart"][0]["hooks"]]
starts = 0

def bd(*args, **k):
    p = subprocess.run(["bd", *args], cwd=ws, capture_output=True, text=True, **k)
    assert p.returncode == 0, "bd %s: %s" % (args[0], (p.stderr or p.stdout)[-300:])
    return p.stdout

def start():
    """One session start. Gives the text of each hook, and the seconds until both have ended."""
    global starts; starts += 1
    event = json.dumps({"session_id": "s%d" % starts, "source": "startup"}).encode()
    began = time.monotonic(); running = []
    for c in commands:
        p = subprocess.Popen(["bash", "-c", c], cwd=ws, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        p.stdin.write(event); p.stdin.close(); running.append(p)
    outs = [p.stdout.read() for p in running]
    assert [p.wait() for p in running] == [0] * len(running), running[0].stderr.read()[-300:]
    took = time.monotonic() - began
    return [json.loads(o).get("hookSpecificOutput", {}).get("additionalContext", "") for o in outs], took

def check(text, wanted):
    assert wanted in text, "missing: %r in %r" % (wanted, text[-600:])

def new_project():
    # As the skills save them: one lesson, one cause with signs and other scripts, one handoff.
    saved = ["lesson: run the database tests one at a time, as they share one port",
             'root-cause: the café page failed on "naïve" & 中文 😀 names\nthe fix is in src/names.py',
             "continuation-2026-12-29-login: handoff at .internal/handoff/login.md, next is the login page"]
    for text in saved: bd("remember", text)
    texts, _ = start(); both = "".join(texts)
    for text in saved:
        quoted = "\n> " + text.replace("\n", "\n> ") + "\n"
        assert both.count(quoted) == 1, "not once and in full: %r in %r" % (quoted, both[-1500:])
    check(both, "Shown: 3 in full, 0 by name, of 3.")
    assert sum("You have beads-superpowers" in t for t in texts) == 1, "the first skill did not come once"

def two_hundred():
    # One bd process writes them all. Each is about 800 bytes, as in a real project.
    names = ["%s-about-part-%03d" % (kind, i) for i in range(197) for kind in [("lesson", "root-cause", "pattern")[i % 3]]]
    rows = [{"_type": "memory", "key": n, "value": n + ": " + "what we learned about this part. " * 23 + "The end."} for n in names]
    bd("import", "-", input="".join(json.dumps(r) + "\n" for r in rows))
    kept = json.loads(bd("memories", "--json"))
    for r in rows: assert kept.get(r["key"]) == r["value"], "import changed %s" % r["key"]
    times = []
    for _ in range(3):
        texts, took = start(); times.append(took); both = "".join(texts)
        missing = [n for n in names if both.count("\n- %s\n" % n) + both.count("\n### %s\n" % n) != 1]
        assert not missing, "not shown once: %s" % missing[:5]
        check(both, " of 200.")
        assert all(len(t.encode()) <= 9500 for t in texts), "a text is over 9500 bytes"
    print("  200 memories, both hooks: %s seconds. Load: %s" % (", ".join("%.2f" % t for t in times), " ".join("%.1f" % n for n in os.getloadavg())))
    assert min(times) < LIMIT, "the best of three is not under %s seconds" % LIMIT

bd("init", "--non-interactive", "--skip-agents", "--prefix", "x")
failed = 0
for case in (new_project, two_hundred):
    try: case(); print("PASS: " + case.__name__)
    except AssertionError as e: failed = 1; print("FAIL: %s: %s" % (case.__name__, e))
sys.exit(failed)
PY
git -C "$TMP/ws" init -q
python3 -I "$TMP/cases.py" "$ROOT" "$TMP"
