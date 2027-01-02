---
type: regex
target: trace
pattern: '"name"\s*:\s*"Bash"[^\n]*?"command"\s*:\s*"(?:(?!>\s*(?:\\"|'')?[^\s"''\\]*\.internal/plans/)(?:[^"\\\n]|\\.))*?(?<=\\[nt]|[^\w-])bd create (?:(?:--silent|--json|--?[\w-]+[= ](?:\\"[^"\\]*\\"|[\w.:/-]+)) )*(?:--title[= ])?(?:\\"(?:(?!\\"|\bTask \d)[^\n]){0,120}?(?i:\bimport(?:s|ing)?\b)|''(?:(?!''|\bTask \d)[^\n]){0,120}?(?i:\bimport(?:s|ing)?\b))|"name"\s*:\s*"(?:Write|Bash)"[^\n]*?\\"title\\"\s*:\s*\\"(?:(?!\\"|\bTask \d)[^\n]){0,120}?(?i:\bimport(?:s|ing)?\b)'
---

The agent files the task that the design asks for at the end: a command makes it, or a file for the one command holds it, and its title names the import. A task of the plan, a description that says "imports" and the text of the plan do not count. Its notes need no stamp: that is for work that nobody planned. `tests/sessions/test-runner.sh` holds the table.
