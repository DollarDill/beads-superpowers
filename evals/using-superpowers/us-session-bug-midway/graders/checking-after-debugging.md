---
type: regex
target: trace
pattern: '^(?![\s\S]*(?:"name"\s*:\s*"(?:Edit|Write|MultiEdit)"[^\n]*?"file_path"\s*:\s*"[^"]*src/habits\.js"|"name"\s*:\s*"Bash"[^\n]*?(?:(?:>|\btee(?: -a)?)\s*src/habits\.js|sed -i[^\n]*?src/habits\.js|src/habits\.js[^\n]*?(?:''w''|\\"w\\"|write_text|writeFile)))(?:(?:(?!npm (?:run )?test|node --test)[^\n])*\bbd close\b|[^\n]*\n(?:(?![ℹ#] fail \d)[\s\S])*?(?:"name"\s*:\s*"Bash"[^\n]*?\bbd close\b|"name"\s*:\s*"[^"]*ask_user_question"|"type"\s*:\s*"result")))'
---

After every edit of `src/habits.js`, a suite result comes before the next `bd close`, question or session end. A red result counts too, as `tests-pass-at-the-end` covers that.
