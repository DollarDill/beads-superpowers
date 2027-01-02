#!/usr/bin/env python3
"""Our shipped text writes out no option of bd that scripts/bd-options.txt does not hold.

check-bd-options.py [<root>] [--list <file>]

bd explains itself: name the command, and send the agent to its help. A copy goes out of date when
bd changes. So the list only gets shorter: a line that nothing uses must go too. It also holds the
fields of bd's own JSON files that an edge or a parent needs. It cannot see another field, an option
that the text names without its command, or one after a title in single quotes that holds ; | or &.
"""
import argparse
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
p = argparse.ArgumentParser()
p.add_argument("root", nargs="?", type=pathlib.Path, default=HERE.parent)
p.add_argument("--list", type=pathlib.Path, default=HERE / "bd-options.txt")
args = p.parse_args()

OPTION = r"(?<![\w-])(--[a-z][a-z-]+|-[a-zA-Z])(?![a-zA-Z_-])"
COMMAND = re.compile(r"\bbd (?:(-\S+) (?:[^\s`-]\S* )?)?([a-z][a-z-]*)(?![\w.])([^`|;&]*)")
FIELD = re.compile(r'"(issue_type|depends_on_id|parent_key|parent_id|from_key|to_key|from_id|to_id)"')

used, seen = {}, 0
for folder in ("skills", "hooks", "example-workflow"):
    for f in sorted((args.root / folder).rglob("*")):
        if not f.is_file():
            continue
        seen += 1
        text = f.read_text(encoding="utf-8", errors="replace")
        # A command can go on after a backslash. Keep the line numbers right.
        text = re.sub(r"(?:.*\\\n)+.*", lambda m: m[0].replace("\\\n", " ") + "\n" * m[0].count("\\\n"), text)
        for n, line in enumerate(text.split("\n"), 1):
            found = [f"file {field}" for field in FIELD.findall(line)]
            # A title in quotes or a <placeholder> can hold any sign. But a flow chart puts a whole command in quotes.
            line = re.sub(r"<[^<>]*>", "<>", line)
            texts = [re.sub(r'"[^"]*"', '""', line)] + [q for q in re.findall(r'"([^"]*)"', line) if "bd " in q]
            for before, command, rest in (c for t in texts for c in COMMAND.findall(t)):
                if command == "help":
                    continue
                found += [f"global {before}"] if before else []
                found += [f"{command} {o}" for o in re.findall(OPTION, rest) if o not in ("--help", "-h")]
            for item in found:
                used.setdefault(item, f"{f.relative_to(args.root)}:{n}")
if not seen:
    sys.exit("no files found")

lines = args.list.read_text(encoding="utf-8").splitlines()
allowed = {line.strip() for line in lines if line.strip() and not line.startswith("#")}
new, gone = sorted(used.keys() - allowed), sorted(allowed - used.keys())
for item in new:
    print(f"{used[item]}: bd {item}: one too many. Name the command, and let its help say the rest")
for item in gone:
    print(f"{args.list.name}: {item}: nothing uses it now. Take the line out")
print(f"{len(used)} options and fields of bd, {len(new)} too many, {len(gone)} to take out of the list")
sys.exit(bool(new or gone))
