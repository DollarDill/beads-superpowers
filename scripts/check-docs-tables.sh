#!/usr/bin/env bash
# No command inside a table of a page that people read. A reader copies a command
# from a code block. In a table it wraps, and has no copy button.
# Optional arguments: files to check, for the self-test. Names of files, settings
# and tools are fine in a table.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [ $# -eq 0 ]; then
  set --
  while IFS= read -r f; do set -- "$@" "$f"; done < <(git ls-files README.md INSTALL.md CONTRIBUTING.md SECURITY.md AGENTS.md .opencode/INSTALL.md 'docs/*.md')
fi
python3 -I - "$@" <<'PY'
import re, sys
TOOLS = "agy bash bd brew bun cd claude codex copilot curl devin droid export gemini gh git grok hermes just muse npm npx opencode pi python3 qwen rm".split()
CMD = re.compile(r"`(?:\$ )?(?:(?:%s) [^`]+|/(?:plugins?|add-plugin|new|beads-superpowers:)[^`]*)`" % "|".join(TOOLS))
bad = 0
for name in sys.argv[1:]:
    fence = False
    for n, line in enumerate(open(name, encoding="utf-8"), 1):
        if line.lstrip().startswith("```"):
            fence = not fence
        if not fence and line.lstrip().startswith("|"):
            for m in CMD.finditer(line):
                bad += 1
                print(f"{name}:{n}: {m.group(0)}")
if not sys.argv[1:]:
    sys.exit("no pages found")
print(f"{len(sys.argv) - 1} pages, {bad} commands in a table. Put each one in a code block")
sys.exit(bad > 0)
PY
