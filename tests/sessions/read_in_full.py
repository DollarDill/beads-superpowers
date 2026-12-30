#!/usr/bin/env python3
"""Which files of a run must have been read in full, and were they?

read_in_full.py links <copy>                               stops on a link or an .mcp.json
read_in_full.py files <copy> <record> <commit>             stops when a file changed since it was read
read_in_full.py mark  <copy> <record> <commit> <image ID>  writes the record
read_in_full.py image <copy> <record> <image ID>           stops when the image is another one

<copy>/plugin is what runs, and <copy>/cases holds the cases of --cases.
Any file can start a program outside the sandbox, beside the sign-in: a hook in a skill's
frontmatter, a plugin that a prompt names, a language server. So every file counts, whatever
its name. Only plain text in a few places does not, and text that is hard to parse is not plain.
"""
import hashlib
import json
import os
import pathlib
import re
import subprocess
import sys

SKILL_KEYS = {"name", "description", "disable-model-invocation"}
PROMPT_KEYS = {"description", "tags", "model", "runs", "max_turns", "timeout_seconds", "allowed_tools", "append_system_prompt"}
CASES = "--cases "


def keys(data):
    """The top-level keys of the frontmatter, or None when it is not in the one simple form."""
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError:
        return None
    if not re.match(r"[\s\ufeff]*---", text):
        return set()
    lines = text.split("\n")
    if lines[0] != "---" or "---" not in lines[1:]:
        return None
    found, block = set(), False
    for line in lines[1:lines.index("---", 1)]:
        if not line.isprintable():
            return None
        if block and (not line or line.startswith(" ")):
            continue
        key = re.fullmatch(r"([A-Za-z_-]+):( .*)?", line)
        if not key or key[1] in found:
            return None
        found.add(key[1])
        block = line == "append_system_prompt: |"
    return found


def exempt(name, data):
    in_cases = name.startswith(CASES)
    parts = name.removeprefix(CASES).split("/")
    folders = {p.lower() for p in parts[:-1]}
    if parts[-1] == "prompt.md" and not folders & {"mocks", "graders"} and (
            len(parts) == 2 if in_cases else len(parts) == 4 and parts[0] == "evals"):
        allowed = PROMPT_KEYS
    elif in_cases or not name.endswith(".md"):
        return False
    elif len(parts) == 1 or parts[0] == "docs":
        return True
    elif parts[0] == "skills" and len(parts) > 2:
        allowed = SKILL_KEYS
    else:
        return False
    found = keys(data)
    return found is not None and found <= allowed


def entries(top):
    """Each file and folder in the copy, as (name, path). It follows no link."""
    for root, prefix in ((top / "plugin", ""), (top / "cases", CASES)):
        for folder, folders, files in os.walk(root):
            for name in folders + files:
                path = pathlib.Path(folder, name)
                yield prefix + path.relative_to(root).as_posix(), path


def show(names):
    # ascii() writes a newline or an escape code as text, so no name can look like another.
    print("\n".join("  " + ascii(n) for n in sorted(names)), flush=True)


def main():
    what, top = sys.argv[1], pathlib.Path(sys.argv[2])
    if what == "links":
        bad = [n for n, p in entries(top) if p.is_symlink() or p.name.lower() == ".mcp.json"]
        if bad:
            show(bad)
            sys.exit("sessions: a symlink or an .mcp.json, listed above. Neither may be in the copy")
        return

    record = pathlib.Path(sys.argv[3])
    old = json.loads(record.read_text(encoding="utf-8")) if record.is_file() else {}
    if what == "image":
        if old.get("image") != sys.argv[4]:
            sys.exit("sessions: the image is not the one that --mark-read recorded. What it installs may have "
                     "changed. Find out what did, then run: just sessions --mark-read")
        return

    now = {}
    for name, path in entries(top):
        if not path.is_dir():
            data = path.read_bytes()
            if not exempt(name, data):
                now[name] = hashlib.sha256(data).hexdigest()
    if what == "mark":
        record.parent.mkdir(parents=True, exist_ok=True)
        new = {"commit": sys.argv[4], "image": sys.argv[5], "files": now}
        record.write_text(json.dumps(new, indent=1) + "\n", encoding="utf-8")
        print(f"sessions: {len(now)} files marked as read in full")
        return

    was = old.get("files", {})
    changed = [n for n in now if was.get(n) != now[n]] + [n for n in was if n not in now and not n.startswith(CASES)]
    if not changed:
        return
    print("sessions: these can run outside the sandbox, and changed since they were last read in full:" if old
          else "sessions: no record says that these were read in full. They can run outside the sandbox:")
    show(changed)
    tracked = [n for n in changed if not n.startswith(CASES)]
    if old and tracked:
        subprocess.run(["git", "--no-pager", "--literal-pathspecs", "diff", "--no-ext-diff", old["commit"], "--", *tracked])
    sys.exit("Read each one in full. Then run: just sessions --mark-read")


main()
