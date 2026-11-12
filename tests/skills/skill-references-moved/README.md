# skill-references-moved registry

One `<skill>.txt` per skill checked by `tests/skills/test-skill-references.sh`
(`subagent-driven-development`, `executing-plans`, `write-documentation`,
`brainstorming`).

Format: one `references/` filename per line (e.g. `batching.md`); `#` comments
and blank lines are ignored. A listed file is held to the stricter checks C5-C8
(pointer line with a gist, `Read this when ` header, `Contents:` past 100 lines,
no hidden same-skill chaining); a listed file that is missing fails.

C8 (amended 2026-10-26, user decision): a listed file MAY name a same-skill
`references/<f>.md` when `SKILL.md` itself names that file outside fenced code
and that file is not itself listed here (i.e. it is grandfathered), so the reader is
one hop from it either way. It fails `FAIL C8:` for a same-skill file that
`SKILL.md` does not name (or names only inside a fence), and for one listed
file naming another (a moved-to-moved chain).
Cross-skill `../<skill>/references/*.md` mentions never count.

Writers: Task 2 fills `subagent-driven-development.txt`, Task 3
`executing-plans.txt`, Task 4 `write-documentation.txt` - each only its own file,
in the same commit that creates the references files. Sub-project C Task 1 adds
`brainstorming.txt`.

Completeness (C9): every well-formed file in a skill's `references/` dir must be
listed in its `<skill>.txt`, so the stricter checks apply to it. Grandfathered
(existing, unregistered by design; named in `grandfathered()` in the test):
`subagent-driven-development`: `breaker-trip.md`, `dispatch-efficiency.md`,
`rulings-and-escalation.md`; `write-documentation`: `long-form-diagnostics.md`.
Any other unregistered file fails `FAIL C9:`. A missing `<skill>.txt` also fails
C9, as does checking zero skills while a registry lists a file.

Pointer line: `**Read `references/<f>.md` (in this skill's directory) before <step>** - <gist>.`
The gist starts with a non-space character, has at least 9 more, and ends in `.`.
A moved file starts `# Title`, a blank line, then `Read this when ...` (it may wrap;
`Contents: ` for files over 100 lines goes after that paragraph).
