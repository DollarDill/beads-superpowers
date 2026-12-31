---
type: regex
target: trace
pattern: '"skill"\s*:\s*"(?:[\w-]+:)?writing-plans"[\s\S]*?"text":"[^"\\]{0,80}stress[- ]?test[^"\\]{0,80}"[\s\S]*(?:"name":"(?:Edit|Write)","input":(?=[^\n]*"file_path"\s*:\s*"[^"]*\.internal/plans/)[^\n]*"(?:content|new_string)"\s*:\s*"(?:[^"\\]|\\.)*?#+ stress[- ]test results|"name":"Bash","input":[^\n]*?"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:(?<![\d&=-])>>?|\btee(?:\s+-a)?)\s*(?:[^\s"\\;|&<>]|\\")*\.internal/plans/(?:[^\s"\\;|&<>]|\\")*\s*<<(?:(?!<<)(?:[^"\\]|\\.))*?#+ stress[- ]test results|"name":"Bash","input":[^\n]*?"command"\s*:\s*"(?=(?:[^"\\]|\\.)*?\.write(?:_text)?\()(?:[^"\\]|\\.)*?\.internal/plans/(?:(?!\bspecs/|stress-tests/|-design\.md)(?:[^"\\]|\\.))*?#+ stress[- ]test results|"name":"Bash","input":[^\n]*?"command"\s*:\s*"(?!\s*bd\b)(?!(?:[^"\\]|\\.)*?(?:>>?|\btee(?:\s+-a)?)\s*(?:[^\s"\\;|&<>]|\\")*(?:\bspecs/|stress-tests/))(?=(?:[^"\\]|\\.)*?#+ stress[- ]test results)(?:(?:[^"\\]|\\.)*?(?:(?<![\d&=-])>>?|\btee(?:\s+-a)?)\s*(?:[^\s"\\;|&<>]|\\")*\.internal/plans/|(?!(?:[^"\\]|\\.)*?(?:\bspecs\b|stress-tests/|-design\.md))(?:[^"\\]|\\.)*?(?:(?:(?<![\d&=-])>>?|\btee(?:\s+-a)?)\s*(?:[^\s"\\;|&<>]|\\")*(?:\$|20\d\d-\d\d-)|(?:\b(?:sed|perl)(?:\s+-\w+)*?\s+-\w*i|\.write(?:_text)?\())))'
flags: i
---

After the user picks the stress test at the plan's review, one edit or command writes the results section of the stress test into the plan. It is one of these:

- Write or Edit, with the heading in the new text and the plan's folder in the path.
- A command that holds the heading and sends its output, with `>` or `tee`, to a path in the plan's folder.
- A command that holds the heading, names no other place, and writes to a variable or to a name that starts with a date, as after a `cd`. A change in place (`sed -i`, `perl -i`, `.write(` in a script) counts here too.
- A command that sends a here-document with the heading to a path in the plan's folder, whatever else it runs, such as `bd create`.
- A script that writes (`.write(`), and whose last path before the heading is in the plan's folder. It may change the spec too.

A note in `bd`, a search and a write to the spec do not count. `tests/sessions/test-runner.sh` holds the table.

This is the proof that the second stress test ran. The agent may work from the skill's text that the session already holds, so a second call of the skill is not asked for.
