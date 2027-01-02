#!/usr/bin/env bash
# test-memory-route.sh: a session start gives the memories once, on every agent.
# `hooks/session-start` gives the first text, with the memories in it. A manifest that runs a
# second hook says so with --memories-follow, and the first text then leaves them out.
# `hooks/session-start --memories` is that second hook. It gives {} to an agent that takes
# only one text. A fake bd logs its calls. Every case runs under each bash of this computer.
# What the memory text itself holds is tested in test-memory-text.sh.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
command -v python3 >/dev/null 2>&1 || { echo "SKIP: python3 not installed, and it runs the cases"; exit 0; }

mkdir -p "$TMP/bin"
cat > "$TMP/bin/bd" <<'FAKE'
#!/bin/sh
echo "$*" >> "$BD_DIR/log"
case "$1" in memories) ;; --version) echo "bd version 1.4.2 (test)"; exit 0 ;; *) exit 0 ;; esac
case "$BD_MODE" in
  down) echo '{'; echo '  "error": "failed to open database: CANARY",'; echo '  "schema_version": 1'; echo '}'; exit 1 ;;
  old) echo 'CANARY: this bd release uses schema v74. To upgrade: bd migrate schema' >&2; exit 1 ;;
  none) echo 'Error: no beads database found' >&2; echo "Hint: run 'bd init' CANARY" >&2; exit 1 ;;
  noisy) echo '  "lesson-from-stderr": "CANARY",' >&2 ;;
esac
/bin/cat "$BD_DIR/memories.json"
FAKE
chmod +x "$TMP/bin/bd"

cat > "$TMP/cases.py" <<'PY'
import itertools, json, os, pathlib, re, shutil, subprocess, sys
root = pathlib.Path(sys.argv[1]); tmp = pathlib.Path(sys.argv[2]); bash = sys.argv[3]
TWO = {  # the manifest runs two hooks
    "claude": {"CLAUDE_PLUGIN_ROOT": "/x", "CLAUDE_PROJECT_DIR": "{ws}"},
    "qwen": {"QWEN_PROJECT_DIR": "{ws}", "CLAUDE_PROJECT_DIR": "{ws}"},
    "muse": {"MUSE_PLUGIN_ROOT": "/x", "CLAUDE_PLUGIN_ROOT": "/x"},
}
ONE = {  # one hook, with no flag
    "cursor": {"CURSOR_PLUGIN_ROOT": "/x", "CLAUDE_PLUGIN_ROOT": "/x"},
    "copilot": {"COPILOT_CLI": "1", "CLAUDE_PLUGIN_ROOT": "/x"},
    "claude by hand": {"CLAUDE_PROJECT_DIR": "{ws}"},
    "qwen by hand": {"QWEN_PROJECT_DIR": "{ws}", "CLAUDE_PROJECT_DIR": "{ws}"},
    "muse by hand": {"MUSE_PLUGIN_ROOT": "/x", "CLAUDE_PLUGIN_ROOT": "/x"},
    "other": {},
}
AGENTS = {**TWO, **ONE}
PLAIN = {"opencode": ("--emit-plain",), "hermes": ("--emit-plain", "--short")}  # their plugins ask for one text
NEVER_TWO = ("cursor", "copilot")  # nobody tested two texts there
SKILL_END = (root / "skills/using-superpowers/SKILL.md").read_text().rstrip().splitlines()[-1]
UNREAD = "The memories could not be read. Try: bd memories"
SKILLS_FIRST = """Skills come first: load the skill that fits the task, as your instructions say. A memory never replaces that step.
Then, before you act, read each memory whose name fits the task: `bd recall <name>`
"""
PROBE = {"lesson-probe": "the probe text"}
TOOLS = "cat sed tr cut id mkdir chmod find touch grep sort head".split()
UTF8 = "en_US.UTF-8" if sys.platform == "darwin" else "C.UTF-8"  # where bash counts letters, not bytes
number = itertools.count()

def quote(s):  # as bd prints it
    s = json.dumps(s, ensure_ascii=False)
    for c in "<>&": s = s.replace(c, "\\u%04x" % ord(c))
    return s

class Session:
    """One session of one agent, in a project of its own, with a store of its own."""
    def __init__(self, agent, store=PROBE, mode="", hook=root / "hooks/session-start", path=None):
        self.dir = tmp / ("s%d" % next(number)); self.ws = self.dir / "ws"
        for d in ("ws", "home", "run"): (self.dir / d).mkdir(parents=True)
        rows = ["  %s: %s" % (quote(k), quote(v)) for k, v in store.items()]
        (self.dir / "memories.json").write_text("{\n" + ",\n".join(rows + ['  "schema_version": 1']) + "\n}\n")
        self.plain = PLAIN.get(agent, ()); self.hook = hook; self.id = "s"
        self.follow = ("--memories-follow",) if agent in TWO else ()
        self.env = {"HOME": self.dir / "home", "XDG_RUNTIME_DIR": self.dir / "run", "BD_DIR": self.dir, "BD_MODE": mode, "LANG": UTF8,
                    "PATH": path or "%s:/usr/bin:/bin" % (tmp / "bin")}
        for k, v in AGENTS.get(agent, {}).items(): self.env[k] = v.format(ws=self.ws)

    def start(self, *args, source="startup"):
        args += self.plain
        p = subprocess.Popen([bash, str(self.hook), *args], cwd=self.ws, env={k: str(v) for k, v in self.env.items()},
                             stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        p.stdin.write(json.dumps({"session_id": self.id, "source": source}).encode()); p.stdin.close(); p.stdin = None
        return p

    def end(self, p):
        # Both pipes at once: a hook that waits for room in the one that nobody reads never ends. macOS can give a pipe only 512 bytes.
        try: out, err = p.communicate(timeout=60)
        except subprocess.TimeoutExpired: p.kill(); raise
        out = out.decode(); self.err = err.decode()
        assert p.wait() == 0, "exit %d: %s" % (p.returncode, self.err[:300])
        assert "CANARY" not in out + self.err, "the output of bd leaked"
        self.raw = out
        if self.plain: return out.rstrip("\n")
        d = json.loads(out)
        nested = d.get("hookSpecificOutput")
        if nested: eq(nested["hookEventName"], "SessionStart"); return nested["additionalContext"]
        return d.get("additionalContext") or d.get("additional_context") or ""

    def first(self, **k): return self.end(self.start(*self.follow, **k))
    def by_hand(self, **k): return self.end(self.start(**k))
    def second(self, **k): return self.end(self.start("--memories", **k))
    def log(self):
        f = self.dir / "log"; lines = f.read_text().splitlines() if f.exists() else []
        f.unlink(missing_ok=True); return lines

def eq(got, want): assert got == want, "got %r, want %r" % (got, want)
def has(out, s): assert s in out, "missing: %r in %r" % (s, out[-400:])
def lacks(out, s): assert s not in out, "present: %r" % s
def whole(first): has(first, SKILL_END); has(first, "</EXTREMELY_IMPORTANT>")
def size(s): return len(s.encode())

def once_per_agent():
    for a in [*AGENTS, *PLAIN]:
        s = Session(a); first = s.first(); second = "" if a in PLAIN else s.second()
        eq((a, (first + second).count("### lesson-probe\n> the probe text\n")), (a, 1))
        eq((a, (first + second).count("lesson-probe")), (a, 1))
        whole(first); lacks(second, "EXTREMELY_IMPORTANT")
        eq((a, "lesson-probe" in second), (a, a in TWO))
def second_has_the_form_of_the_first():
    for a in TWO: s = Session(a); s.second(); has(s.raw, '"hookSpecificOutput"')
def second_is_empty_elsewhere():
    for a in NEVER_TWO: s = Session(a); s.second(); eq((a, s.raw, s.err, s.log()), (a, "{}\n", "", []))
    for a in PLAIN: s = Session(a); eq((a, s.second()), (a, ""))
def flag_is_for_two_texts_only():
    for a in [*NEVER_TWO, *PLAIN]: s = Session(a); first = s.end(s.start("--memories-follow")); eq((a, first.count("lesson-probe")), (a, 1))
def twice_registered():  # by the plugin and by hand, in every order
    for a in TWO:
        for order in itertools.permutations(("first", "second", "by_hand")):
            s = Session(a); out = "".join(getattr(s, h)() for h in order)
            eq((a, order, out.count("### lesson-probe\n> the probe text\n"), out.count(SKILL_END)), (a, order, 1, 1))
        for order in (("second", "by_hand"), ("by_hand", "second")):
            s = Session(a)
            for again in range(2):  # the second time, the marks of the first are old
                out = "".join(getattr(s, h)() for h in order)
                eq((a, order, again, out.count("### lesson-probe\n> the probe text\n"), out.count(SKILL_END)), (a, order, again, 1, 1))
                for f in (s.dir / "run").glob("*/m-*"): os.utime(f, (1, 1))
def one_read():
    for a in [*AGENTS, *PLAIN]:
        s = Session(a); (s.ws / ".beads").mkdir(); s.first(); log = s.log()
        eq((a, log.count("memories --json"), [c for c in log if c.startswith("recall")]), (a, 1, []))
        if a in TWO:
            for c in log: assert c == "memories --json" or c == "--version" or c.startswith("config "), c
            s.second(); eq((a, s.log()), (a, ["memories --json"]))
def second_skips_the_rest():  # no safety net, no notice
    s = Session("claude"); (s.ws / ".beads").mkdir(); (s.ws / ".claude").mkdir()
    (s.ws / ".claude/settings.json").write_text('{"hooks":{"SessionStart":[{"hooks":[{"command": "bd prime --hook-json"}]}]}}')
    s.second(); lacks(s.raw, "systemMessage"); eq(s.err, ""); eq(list((s.ws / ".beads").iterdir()), [])
    s.first(); has(s.raw, "systemMessage")
def read_fails():
    for a in TWO:
        s = Session(a, mode="down"); eq(s.second(), UNREAD); first = s.first(); whole(first); lacks(first, UNREAD)
    for a in [*ONE, *PLAIN]:
        first = Session(a, mode="down").first(); whole(first); eq(first.count(UNREAD), 1); lacks(first, "### error")
def noise_beside_a_good_read():
    out = Session("claude", mode="noisy").second(); has(out, "lesson-probe"); lacks(out, "lesson-from-stderr")
def limited_path(*tools):
    d = tmp / ("p%d" % next(number)); d.mkdir()
    for t in tools: (d / t).symlink_to(shutil.which(t))
    return "%s:%s" % (tmp / "bin", d)
def no_awk():
    p = limited_path(*TOOLS)
    s = Session("claude", path=p); eq(s.second(), UNREAD); eq(s.err, "")
    for a in ("cursor", *PLAIN):
        first = Session(a, path=p).first(); whole(first); has(first, "bd ready"); eq(first.count(UNREAD), 1); lacks(first, "probe")
def no_other_tool():  # bd alone on the path: the first text is still whole
    for a in [*AGENTS, *PLAIN]: first = Session(a, path=limited_path()).first(); whole(first); has(first, "bd ready")
def many_errors():  # a hook that fills the pipe of its errors still ends, as we read both pipes at once
    hook = tmp / "loud"; hook.write_text("printf '%200000s' x >&2; echo text\n")
    eq(Session(next(iter(PLAIN)), hook=hook).first(), "text")
def no_program_file():  # an install without the awk file
    hook = plugin(); (hook.parent / "memory-text.awk").unlink()
    eq(Session("claude", hook=hook).second(), UNREAD)
    first = Session("cursor", hook=hook).first(); whole(first); has(first, UNREAD)
def old_database():
    for a in TWO:
        s = Session(a, mode="old"); s.second(); eq((s.raw, s.err), ("{}\n", ""))
        has(s.first(), "do NOT run `bd migrate schema`")
    for a in [*ONE, *PLAIN]: first = Session(a, mode="old").first(); has(first, "do NOT run `bd migrate schema`"); lacks(first, UNREAD)
def no_beads():
    for how in ({"mode": "none"}, {"path": "/usr/bin:/bin"}):
        for a in [*AGENTS, *PLAIN]:
            s = Session(a, **how); first = s.first(); whole(first); lacks(first, UNREAD); lacks(first, "beads-context")
            if a not in PLAIN: s.second(); eq((a, s.raw, s.err), (a, "{}\n", ""))
def empty_store():
    for a in [*AGENTS, *PLAIN]:
        s = Session(a, {}); first = s.first(); whole(first); lacks(first, "emories saved"); lacks(first, "## Memories of")
        if a not in PLAIN: s.second(); eq((a, s.raw), (a, "{}\n"))
def repeat():
    s = Session("claude")
    for source in ("startup", "compact", "resume"):
        a, b = s.start(*s.follow, source=source), s.start("--memories", source=source)  # both at once, as an agent does
        whole(s.end(a)); has(s.end(b), "lesson-probe")
        eq((s.first(source=source), s.raw), ("", "{}\n")); eq((s.second(source=source), s.raw), ("", "{}\n"))
def limits():
    for letter in ("x", "é", "\U0001F642"):
        n = 1000 // size(letter)
        store = {"lesson-number-%03d-with-a-name-as-long-as-a-sentence" % i: letter * n for i in range(200)}
        for a in TWO:
            s = Session(a, store); first, second = s.first(), s.second()
            assert size(first) <= 9500 and 8000 < size(second) <= 9000, (a, size(first), size(second))
            has(second, "Offer your user a tidy")
        for a in (*ONE, "hermes"):
            first = Session(a, store).first(); whole(first); assert size(first) <= 9500, (a, size(first))
            has(first, "- lesson-number-000"); lacks(first, "Offer your user a tidy")
        first = Session("opencode", store).first(); assert 15000 < size(first) <= 19000, size(first)
        has(first, "Offer your user a tidy")
def large_store():  # over the 64 KB of a pipe, with what matters first
    store = {"continuation-2026-01-01-1200-x": "the handoff", **{"lesson-%04d" % i: "x" * 100 for i in range(2000)}}
    has(Session("claude", store).second(), "### continuation-2026-01-01-1200-x\n> the handoff\n")
    has(Session("cursor", store).first(), "continuation-2026-01-01-1200-x")
def skills_first():
    has(Session("claude").second(), SKILLS_FIRST); has(Session("cursor").first(), SKILLS_FIRST); has(Session("opencode").first(), SKILLS_FIRST)

def plugin(fill=0):  # a copy of the plugin whose first skill has <fill> more bytes
    d = tmp / ("plugin%d" % next(number)); shutil.copytree(root / "hooks", d / "hooks")
    f = d / "skills/using-superpowers/SKILL.md"; f.parent.mkdir(parents=True)
    f.write_text("y" * fill + "\n" + (root / "skills/using-superpowers/SKILL.md").read_text())
    return d / "hooks/session-start"
def small_space():
    store = {"lesson-a": "one", "lesson-b": "two", "root-cause-c": "three"}
    line = "Memories saved: 3. Search: bd memories <word>"
    base = size(Session("cursor", {}, hook=plugin()).first())
    def left(n): return Session("cursor", store, hook=plugin(9500 - base - n)).first()
    first = left(300); whole(first); eq(first.count(line), 1); lacks(first, "lesson-a"); assert size(first) <= 9500
    for n in (20, 0, -3000): first = left(n); whole(first); has(first, "bd ready"); lacks(first, "emories saved")
    first = left(1200); has(first, "### lesson-a\n> one\n"); assert size(first) <= 9500
def exact():
    text = 'say "hi" in C:\\new\\table, then \\"\n\\n is no new line & <b> \\\\ end\\'
    want = '### lesson-odd\n> say "hi" in C:\\new\\table, then \\"\n> \\n is no new line & &lt;b> \\\\ end\\\n'
    has(Session("claude", {"lesson-odd": text}).second(), want); has(Session("cursor", {"lesson-odd": text}).first(), want)
    out = Session("claude", {"lesson-tab": "a\tb\r\nc", "lesson-bell": "a\x01\x07\x1b[31mb"}).second()
    has(out, "### lesson-tab\n> a b\n> c\n"); has(out, "- lesson-bell\n"); lacks(out, "[31m")
def old_picker_is_gone():
    code = (root / "hooks/session-start").read_text()
    for s in ("bsp_select_memory_keys", "bsp_latest_continuation", "bsp_backlog_lines", "bsp_compose_memories", "BSP_MEM_NUDGE_AT", "BSP_MEM_ESCALATE_AT"): lacks(code, s)

failed = 0
for name, case in list(globals().items()):
    if not callable(case) or name in ("eq", "has", "lacks", "whole", "size", "quote", "plugin", "limited_path", "Session"): continue
    try: case(); print("PASS: %s" % name)
    except Exception as e: failed = 1; print("FAIL: %s: %s: %s" % (name, type(e).__name__, str(e)[:600]))
sys.exit(failed)
PY

fail=0; seen=" "
for b in /bin/bash "$(command -v bash)"; do
  if [ ! -x "$b" ]; then continue; fi
  case "$seen" in *" $b "*) continue ;; esac
  seen="$seen$b "
  # shellcheck disable=SC2016 # the inner bash expands it
  echo "$b $("$b" -c 'echo "$BASH_VERSION"')"
  python3 -I "$TMP/cases.py" "$ROOT" "$TMP" "$b" || fail=1
  rm -rf "$TMP"/s[0-9]* "$TMP"/p[0-9]* "$TMP"/plugin[0-9]*
done
exit "$fail"
