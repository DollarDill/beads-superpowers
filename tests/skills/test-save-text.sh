#!/usr/bin/env bash
# test-save-text.sh: the save text that the skills give, run on a real bd.
# It takes the block out of one skill, as an agent reads it, puts in a name and a text, and
# runs it in a project of its own in a temporary folder. check-convention-sync.sh holds the
# block the same in the other skills. It runs the blocks of the tidy, memory-curator, too.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
command -v bd >/dev/null 2>&1 || { echo "SKIP: bd not installed, and this test needs the real one"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "SKIP: python3 not installed, and it runs the cases"; exit 0; }
# Without a folder of its own, bd would write somewhere else. So stop.
TMP=$(mktemp -d) && [ -d "$TMP" ] || { echo "FAIL: no temporary folder"; exit 1; }
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/ws" "$TMP/home" "$TMP/run" || { echo "FAIL: no folders for the test"; exit 1; }

# No setting of this computer reaches bd, so it can never open the database of a real project.
for v in $(env | sed -nE 's/^((BEADS|BD)_[A-Z0-9_]*)=.*/\1/p'); do unset "$v"; done
# A git hook sets these, and they would turn git and bd here to its repository.
unset GIT_DIR GIT_WORK_TREE
export HOME="$TMP/home" XDG_RUNTIME_DIR="$TMP/run" BD_NON_INTERACTIVE=1

cat > "$TMP/cases.py" <<'PY'
import json, os, pathlib, re, shutil, subprocess, sys
root = pathlib.Path(sys.argv[1]); tmp = pathlib.Path(sys.argv[2]); ws = tmp / "ws"
SKILL = "skills/verification-before-completion/SKILL.md"
NAME = "<kind>-<what-it-says>"
HOSTILE = r"""- Don't run `touch PWNED1` or $(touch PWNED2); it's (odd) "quoted" 'x' \n $HOME a) case ;; `touch PWNED3`
second line! }
EOF"""

def bd(*args):
    return subprocess.run(["bd", *args], cwd=ws, capture_output=True, text=True, timeout=120)

def kept():
    p = bd("memories", "--json")
    assert p.returncode == 0, "bd memories: %s" % (p.stderr or p.stdout)[-300:]
    return json.loads(p.stdout)

def block():
    blocks = re.findall(r"^```bash\n(.*?)^```$", (root / SKILL).read_text(), re.M | re.S)
    found = [b for b in blocks if "bd recall " + NAME in b]
    assert len(found) == 1, "no save block in %s" % SKILL
    return found[0]

def save(shell, name, text):
    """Runs the block as an agent does, with its name and its text put in."""
    script = block().replace(NAME, name)
    place = "\n<insight, no LESSON line>\n"
    assert place in script, "no place for the text in the block"
    script = script.replace(place, "\n" + text + "\n")
    p = subprocess.run([shell, "-c", script], cwd=ws, capture_output=True, text=True, timeout=120)
    assert p.returncode == 0, "%s: %s" % (shell, (p.stderr or p.stdout)[-300:])
    return p.stdout

def shells():
    found = [s for s in ("/bin/bash", "/bin/sh", shutil.which("zsh"), shutil.which("dash")) if s and pathlib.Path(s).exists()]
    for b in (shutil.which("bash"), "/opt/homebrew/bin/bash", "/usr/local/bin/bash"):
        if b and b not in found and pathlib.Path(b).exists():
            v = subprocess.run([b, "-c", "echo ${BASH_VERSINFO[0]}"], capture_output=True, text=True).stdout.strip()
            if v.isdigit() and int(v) >= 4:
                found.append(b); break
    return found

def hostile_text():
    for i, shell in enumerate(shells()):
        name = "lesson-hostile-%d" % i
        save(shell, name, HOSTILE)
        ran = [str(p) for p in tmp.rglob("PWNED*")]
        assert not ran, "%s ran a command from the lesson: %s" % (shell, ran)
        got = bd("recall", name).stdout
        assert got == HOSTILE + "\n", "%s changed the lesson: %r" % (shell, got)
    print("  shells: %s" % " ".join(shells()))

def open_alike():
    head = "never run the database tests in parallel because of port "
    for letter in "AB":
        save("/bin/bash", "lesson-port-" + letter.lower(), head + letter)
    texts = list(kept().values())
    missing = [head + l for l in "AB" if head + l not in texts]
    assert not missing, "not kept: %s" % missing

def name_taken():
    free = bd("recall", "lesson-not-yet-taken")
    assert free.returncode == 1, "a free name: exit %d" % free.returncode
    for i, shell in enumerate(shells()):
        name = "lesson-taken-%d" % i
        save(shell, name, "the first lesson")
        out = save(shell, name, "another lesson")
        got = bd("recall", name).stdout
        assert got == "the first lesson\n", "%s replaced the lesson: %r" % (shell, got)
        assert "the first lesson" in out, "%s did not print the lesson that holds the name: %r" % (shell, out)

def hook_line():
    """The line at the session start may be all that an agent reads, so it must be safe alone."""
    env = dict(os.environ, CLAUDE_PROJECT_DIR=str(ws))
    p = subprocess.run(["/bin/bash", str(root / "hooks/session-start"), "--emit-plain"], cwd=ws, env=env,
                       stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=120)
    assert p.returncode == 0, "the hook: %s" % (p.stderr or p.stdout)[-300:]
    lines = [l for l in p.stdout.splitlines() if "save a memory:" in l]
    assert len(lines) == 1, "no save advice in the output of the hook: %d lines" % len(lines)
    forbidden = re.search(r"with no (.*) in the lesson", lines[0])
    assert forbidden, "the advice forbids nothing: %r" % lines[0]
    missing = [w for w in ('"', "backtick", "$") if w not in forbidden.group(1)]
    assert not missing, "the advice does not forbid %s: %r" % (missing, lines[0])
    commands = [c for c in re.findall(r"`([^`]*)`", lines[0]) if "bd remember" in c]
    assert len(commands) == 1 and "<name>" in commands[0] and "<lesson>" in commands[0], "no command to run: %r" % lines[0]
    for i, shell in enumerate(shells()):
        name = "lesson-hook-%d" % i
        for text in ("the first lesson", "another lesson"):
            script = commands[0].replace("<name>", name).replace("<lesson>", text)
            p = subprocess.run([shell, "-c", script], cwd=ws, capture_output=True, text=True, timeout=120)
            assert p.returncode == 0, "%s: %s" % (shell, (p.stderr or p.stdout)[-300:])
            got = bd("recall", name).stdout
            assert got == "the first lesson\n", "%s: after %r the memory is %r" % (shell, text, got)
        assert "the first lesson" in p.stdout, "%s did not print the lesson that holds the name: %r" % (shell, p.stdout)
    missing = [k for k in ("lesson-", "root-cause-", "pattern-", "correction-", "preference-") if k not in lines[0]]
    assert not missing, "the advice names no kind %s: %r" % (missing, lines[0])

def no_old_form():
    old = [str(f.relative_to(root)) for f in shipped() if b'bd remember "' in f.read_bytes()]
    assert not old, "still the old form: %s" % old

CURATOR = "skills/memory-curator/SKILL.md"

def shipped():
    return [f for d in ("skills", ".claude/skills", "example-workflow")
            for f in sorted((root / d).rglob("*")) if f.is_file()]

def no_marks():
    """A name says what a memory is. orient.sh drops the marks of old memories by a pattern that this does not match."""
    marks = re.compile(rb"@(type|created|salience|refs|tags)\b")
    found = [str(f.relative_to(root)) for f in shipped() if marks.search(f.read_bytes())]
    assert not found, "still a mark: %s" % found

def one_place_offers():
    """Only the session start offers the tidy, so no other skill names it."""
    found = [str(f.relative_to(root)) for f in shipped()
             if f.suffix == ".md" and "skills" in f.relative_to(root).parts and f != root / CURATOR and b"memory-curator" in f.read_bytes()]
    assert not found, "the tidy is named in: %s" % found

def tidy_block(part):
    blocks = re.findall(r"^```bash\n(.*?)^```$", (root / CURATOR).read_text(), re.M | re.S)
    found = [b for b in blocks if part in b]
    assert len(found) == 1, "%d blocks with %r in %s" % (len(found), part, CURATOR)
    return found[0]

RENAME, FORGET = 'bd recall -- "$new"', "bd forget -- '<old-name>'"

def tidy(shell, part, env=None, **names):
    script = tidy_block(part)
    for place, value in names.items():
        place = "<%s>" % place.replace("_", "-")
        assert place in script, "no %s in the block" % place
        script = script.replace(place, value)
    return subprocess.run([shell, "-c", script], cwd=ws, env=env, capture_output=True, text=True, timeout=120)

def remember(name, text):
    assert bd("remember", "--key", name, "--", text).returncode == 0, "no memory %r for the test" % name

def nothing_ran(shell):
    ran = [str(f) for f in tmp.rglob("PWNED*")]
    for f in ran: os.remove(f)
    assert not ran, "%s ran a command from a memory: %s" % (shell, ran)

def rename():
    """The old name goes only when the new one holds the same text."""
    for i, shell in enumerate(shells()):
        old, new = "note `touch PWNED4` $(touch PWNED5) %d" % i, "lesson-renamed-%d" % i
        assert bd("remember", "--key", old, "--", HOSTILE).returncode == 0, "no memory to rename"
        p = tidy(shell, RENAME, old_name=old, new_name=new)
        assert p.returncode == 0, "%s: %s" % (shell, (p.stderr or p.stdout)[-300:])
        got = kept()
        assert got.get(new) == HOSTILE and old not in got, "%s did not rename: %r" % (shell, got.get(new))
        ran = [str(f) for f in tmp.rglob("PWNED*")]
        assert not ran, "%s ran a command from the memory: %s" % (shell, ran)

        bd("remember", "--key", "note-%d" % i, "--", "a text of its own")
        for name, why in ((new, "a taken name"), ("note-%d" % i, "its own name")):
            p = tidy(shell, RENAME, old_name="note-%d" % i, new_name=name)
            got = kept()
            assert p.returncode != 0, "%s: %s looks like a success" % (shell, why)
            assert got.get("note-%d" % i) == "a text of its own" and got.get(new) == HOSTILE, "%s: %s lost a memory" % (shell, why)

def forget_shows_nothing():
    """bd prints the start of the text that it forgets, and that text may be a credential."""
    for i, shell in enumerate(shells()):
        old, value = "note `touch PWNED6` %d" % i, "made-up-value-%d" % i
        remember(old, value)
        p = tidy(shell, FORGET, old_name=old)
        assert p.returncode == 0 and old not in kept(), "%s did not forget: %s" % (shell, p.stderr[-300:])
        assert value not in p.stdout + p.stderr, "%s shows the text: %r" % (shell, p.stdout)
        nothing_ran(shell)
    loud = [l for b in re.findall(r"^```bash\n(.*?)^```$", (root / CURATOR).read_text(), re.M | re.S)
            for l in b.splitlines() if "bd forget" in l and ">/dev/null" not in l]
    assert not loud, "a forget that shows the text: %s" % loud
    loud = ["%s: %s" % (f.relative_to(root), c) for f in shipped() if f.suffix == ".md"
            for c in re.findall(r"bd forget (?:--|[<\"'])[^`\n]*", f.read_text()) if ">/dev/null" not in c]
    assert not loud, "a skill gives a forget that shows the text: %s" % loud

def forget_needs_a_yes():
    """A skill that finds a wrong memory outside the tidy asks before it goes."""
    lines = [l for l in (root / "skills/receiving-code-review/SKILL.md").read_text().splitlines() if "bd forget" in l]
    assert len(lines) == 1 and "only after a yes" in lines[0], "a forget without a yes: %s" % lines

def failing_bd(command, name, text=""):
    """The settings that put a stand-in before bd. It fails one call, and passes on every other."""
    stand_in, once = tmp / "stand-in", tmp / "failed-once"
    stand_in.mkdir(exist_ok=True)
    (stand_in / "bd").write_text("""#!/bin/sh
if [ "$1" = "$FAIL_COMMAND" ] && [ "$3" = "$FAIL_NAME" ] && [ ! -e "$FAIL_ONCE" ]; then
  : > "$FAIL_ONCE"; printf '%s\\n' "$FAIL_TEXT" >&2; exit 1
fi
exec "$REAL_BD" "$@"
""")
    (stand_in / "bd").chmod(0o755)
    return once, dict(os.environ, PATH="%s:%s" % (stand_in, os.environ["PATH"]), REAL_BD=shutil.which("bd"),
                      FAIL_COMMAND=command, FAIL_NAME=name, FAIL_ONCE=str(once), FAIL_TEXT=text)

def failed_read_replaces_nothing():
    """Only the answer that the name is missing makes it free. So one read of the new name fails here."""
    for i, shell in enumerate(shells()):
        old, new = "note-read-%d" % i, "lesson-read-%d" % i
        remember(old, "the text to move"); remember(new, "another lesson")
        for text in ("Error: no beads database found", "", "Memory not found: " + new):
            once, env = failing_bd("recall", new, text)
            p = tidy(shell, RENAME, env=env, old_name=old, new_name=new)
            assert once.exists(), "%s: the stand-in failed no read" % shell
            once.unlink()
            got = kept()
            assert got.get(new) == "another lesson", "%s replaced a lesson after %r: %r" % (shell, text, got.get(new))
            assert got.get(old) == "the text to move" and p.returncode != 0, "%s: %r looks like a success" % (shell, text)

def rename_again():
    """A forget that fails leaves the text under both names. The same block, run again, removes the old one."""
    for i, shell in enumerate(shells()):
        old, new = "note-again-%d" % i, "lesson-again-%d" % i
        remember(old, HOSTILE)
        once, env = failing_bd("forget", old)
        p = tidy(shell, RENAME, env=env, old_name=old, new_name=new)
        assert once.exists(), "%s: the stand-in failed no forget" % shell
        once.unlink()
        got = kept()
        assert "Renamed" not in p.stdout and got.get(old) == got.get(new) == HOSTILE, "%s: %r" % (shell, p.stdout)
        p = tidy(shell, RENAME, old_name=old, new_name=new)
        got = kept()
        assert "Renamed" in p.stdout and old not in got and got.get(new) == HOSTILE, "%s did not finish: %r" % (shell, p.stderr[-300:])
    text = " ".join((root / CURATOR).read_text().split("**Rename.**")[1].split("```")[0].split())
    for case in ("another text: pick another name", "the same text, no memory, or an error: run the block once more. still no \"renamed\": stop, and tell the user"):
        assert case in text.lower(), "no answer for %r: %r" % (case, text)

def duplicate():
    """The rename block removes an exact duplicate, and the name to keep stays."""
    for i, shell in enumerate(shells()):
        old, new = "note-twice-%d" % i, "lesson-twice-%d" % i
        remember(old, HOSTILE); remember(new, HOSTILE)
        p = tidy(shell, RENAME, old_name=old, new_name=new)
        got = kept()
        assert p.returncode == 0 and old not in got and got.get(new) == HOSTILE, "%s: %s" % (shell, (p.stderr or p.stdout)[-300:])

def name_never_runs():
    """A stored name can hold a command. A tombstone names it, and an update puts its name bare."""
    bad = "lesson-$(touch PWNED_T)"
    for i, shell in enumerate(shells()):
        old, plain = "lesson-old-%d" % i, "lesson-plain-%d" % i
        remember(old, "a text")
        tidy(shell, "[superseded", old_name=old, new_name=bad, YYYY_MM_DD="2026-01-09")
        nothing_ran(shell)
        assert kept().get(old) == "[superseded 2026-01-09 by %s] a text" % bad, "%s: %r" % (shell, kept().get(old))

        remember(bad, "a text")
        tidy(shell, RENAME, old_name=bad, new_name=plain)
        update = block()[block().index("{ bd remember"):].replace(NAME, plain).replace("<insight, no LESSON line>", "both facts")
        subprocess.run([shell, "-c", update], cwd=ws, capture_output=True, text=True, timeout=120)
        nothing_ran(shell)
        got = kept()
        assert got.get(plain) == "both facts" and bad not in got, "%s did not update: %r" % (shell, got.get(plain))
    rule = re.search(r"- \*\*UPDATE\*\*.*?(?=\n   - )", (root / CURATOR).read_text(), re.S).group(0)
    assert "rename it first" in " ".join(rule.split()), "an update does not rename a name with a command first: %r" % rule
    assert 'only if that prints "Renamed"' in " ".join(rule.split()), "an update goes on after a rename that refused: %r" % rule

def withdraw():
    """The mark opens the text, where the session start looks for it, and the text stays whole."""
    for i, shell in enumerate(shells()):
        old = "lesson-withdrawn-%d" % i
        bd("remember", "--key", old, "--", HOSTILE)
        p = tidy(shell, "[superseded", old_name=old, new_name="lesson-b", YYYY_MM_DD="2026-01-09")
        assert p.returncode == 0, "%s: %s" % (shell, (p.stderr or p.stdout)[-300:])
        got = kept().get(old)
        assert got == "[superseded 2026-01-09 by lesson-b] " + HOSTILE, "%s: %r" % (shell, got)
        p = tidy(shell, "[superseded", old_name=old, new_name="lesson-c", YYYY_MM_DD="2026-01-10")
        assert kept().get(old) == got, "%s: a second mark: %r" % (shell, kept().get(old)[:90])
        ran = [str(f) for f in tmp.rglob("PWNED*")]
        assert not ran, "%s ran a command from the memory: %s" % (shell, ran)
        # The session start takes the mark in any case, so a second one adds nothing.
        for mark in ("[Superseded", "[SUPERSEDED"):
            text = mark + " by hand] a text"
            remember(old, text)
            tidy(shell, "[superseded", old_name=old, new_name="lesson-c", YYYY_MM_DD="2026-01-10")
            assert kept().get(old) == text, "%s: a second mark: %r" % (shell, kept().get(old)[:90])

p = bd("init", "--non-interactive", "--skip-agents", "--prefix", "x")
if p.returncode != 0:
    sys.exit("FAIL: bd init: %s" % (p.stderr or p.stdout)[-300:])
failed = 0
for case in (hostile_text, open_alike, name_taken, hook_line, no_old_form, no_marks, one_place_offers, rename,
             forget_shows_nothing, forget_needs_a_yes, rename_again, failed_read_replaces_nothing, duplicate, name_never_runs, withdraw):
    try: case(); print("PASS: " + case.__name__)
    except AssertionError as e: failed = 1; print("FAIL: %s: %s" % (case.__name__, e))
sys.exit(failed)
PY
git -C "$TMP/ws" init -q
python3 -I "$TMP/cases.py" "$ROOT" "$TMP"
