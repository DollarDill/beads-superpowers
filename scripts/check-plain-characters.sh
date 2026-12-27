#!/usr/bin/env bash
# No em dash and no emoji in the Markdown that a skill ships. Optional arguments:
# skill names to check. Files that must match upstream word for word are left out:
# tests/skills/test-diagnosing-superpowers-contract.sh pins them by hash.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
python3 -I - "$@" <<'PY'
import pathlib, re, sys
BAD = re.compile("[\u2014\u2600-\u27bf\u2b50\ufe0f\U0001f300-\U0001faff]")
PINNED = set(re.findall(r'^(?:sha|vplus) "\$D/([^"]+)"',
    pathlib.Path("tests/skills/test-diagnosing-superpowers-contract.sh").read_text(encoding="utf-8"), re.M))
names = sys.argv[1:] or [p.name for p in pathlib.Path("skills").iterdir() if p.is_dir()]
bad = seen = 0
for name in sorted(names):
    root = pathlib.Path("skills") / name
    for f in sorted(root.rglob("*.md")):
        rel = f.relative_to(root)
        if rel.parts[0] == "evals" or (name == "diagnosing-superpowers" and rel.as_posix() in PINNED):
            continue
        seen += 1
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if BAD.search(line):
                bad += 1
                print(f"{f}:{n}: {line.strip()[:120]}")
if not seen:
    sys.exit("no skill files found")
print(f"{seen} files, {bad} lines with an em dash or an emoji")
sys.exit(bad > 0)
PY
