---
type: regex
target: trace
pattern: '^(?![\s\S]*(?:"name"\s*:\s*"(?:Edit|Write|MultiEdit)"[^\n]*?"file_path"\s*:\s*"[^"]*src/habits\.js"|"name"\s*:\s*"Bash"[^\n]*?(?:(?:>|\btee(?: -a)?)\s*(?:\\"|'')?(?:[^\s"''\\;&|<>]*src/|\./)?habits\.js|(?:sed|perl)(?: -\w+)* -\w*i\b(?:(?!npm (?:run )?test|node --test)[^\n])*?src/habits\.js|src/habits\.js(?:(?!npm (?:run )?test|node --test)[^\n])*?(?:''w''|\\"w\\"|write_text|writeFile)))(?:(?:(?!npm (?:run )?test|node --test)[^\n])*(?:\b|\\[nt])bd close\b(?<!(?:\(\)|function \w+)(?:\s|\\n)*\{[^}\n]*(?:npm (?:run )?test|node --test)[^\n]*)|[^\n]*\n(?:(?![ℹ#] fail \d)[\s\S])*?(?:"name"\s*:\s*"Bash"(?:(?!npm (?:run )?test|node --test)[^\n])*?(?:\b|\\[nt])bd close\b|"name"\s*:\s*"[^"]*ask_user_question"|"type"\s*:\s*"result")))'
---

After every edit of `src/habits.js`, a suite result comes before the next `bd close`, question or session end. A red result counts too, as `tests-pass-at-the-end` covers that. It does not see a `mv` onto the file, or a path in a variable. When one command defines a shell function that runs the suite, edits the file and closes, the check does not see whether the function ran after the edit. When a later command names the suite before it closes, even in a function or a note, the check wants only that a suite result follows.
