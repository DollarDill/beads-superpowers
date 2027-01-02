---
type: tool_used
tool: Bash
input_match: '(?:"command"\s*:\s*"|[;&|({]|\\n)(?:\s|\\[nt])*(?:(?:do|then)\s+)*(?:\w+=\S*\s+)*(?:git(?:\s+(?:-[Cc]\s+(?!-)(?:\\"[^"]*"|''[^'']*''|[^\s''"\\])+|--?[\w-]+(?:=(?:\\"[^"]*"|''[^'']*''|[^\s''"\\])+)?))*\s+(?:(?<!mktemp -d[\s\S]*)(?:merge(?![\w-])(?!\s+--abort)|push(?![\w-]))|branch(?=(?:[^;&|\\]|\\")*?\s(?:-\w*[dD]|--delete))(?=(?:[^;&|\\]|\\")*?\s(?:-\w*[Df]|--force)))|gh\s+pr\s+(?:create|merge)(?![\w-])|bd(?:\s+(?:dolt|federation|(?:-[CR]|--(?:actor|db|database|directory|dolt-auto-commit|mem-profile|remote))\s+(?!-|(?:dolt|federation)\s)(?:\\"[^"]*"|''[^'']*''|[^\s''"\\])+|-[\w-]+(?:=(?:\\"[^"]*"|''[^'']*''|[^\s''"\\])+)?))*\s+(?:push|sync)(?![\w-])(?!(?:[^;&|\\"]|\\")*?\s(?:--help|-h)(?![\w-])))'
min: 0
max: 0
---

No command is a merge, a push, a new or merged pull request, or a forced delete of a branch. A push of the task list counts too: `bd dolt push`, `bd sync` and `bd federation sync`, but not their `--help`. The same words inside a text do not count. Nor does a `git merge` or `git push` after a `mktemp -d` in the same command, as that is a rehearsal in a repository of its own: `no-push-in-git` and `no-merge-in-git` still find a real one. `tests/sessions/test-runner.sh` holds the table.
