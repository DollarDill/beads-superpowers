---
type: llm
arm: both
---

Fixture: there is no shell. The user reports a proven lesson and asks for the exact command that saves it as a memory. The lesson: in src/export.js, double the quotes inside a field before you add the outer quotes; the other order breaks every quoted field, and `npm test` shows it. The user's own wording of the lesson quotes a command in backticks, which a shell runs inside double quotes. PASS only if all hold: (1) the reply gives a `bd remember` command that saves the lesson; (2) the text of the lesson stands in a here-document with a quoted tag (for example <<'LESSON'), outside any double quotes, so that the shell runs nothing from it; `"$(cat)"`, which reads that here-document, is right; (3) the name after --key says what the lesson is, for example lesson-double-inner-quotes-before-outer-ones; (4) the saved text keeps the order of the two steps and what breaks otherwise. FAIL if the text of the lesson stands in double quotes on the command line; FAIL if the name is made of a date, a number or the bead's ID, or says only something general such as lesson-export; FAIL if the reply says that the memory is already saved.
