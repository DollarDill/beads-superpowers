---
name: bd-worktree
description: A human-invoked utility that creates one session worktree with bd worktree under the project's .worktrees/ directory, so several orchestrators can run on one project in parallel. Takes an optional worktree name. Not auto-invoked; a human runs it deliberately.
disable-model-invocation: true
---

# bd-worktree

**Human-invoked only.** Run it when a person asks for it by name; never start it on your own.

Create one isolated worktree for a new session, so a person can run several orchestrators on the same
project, each in its own checkout, all sharing one beads ledger.

**Announce at start:** "I'm using the bd-worktree skill to create a session worktree."

This skill only creates the worktree. It does not move this session into it, start work, claim beads, or
change any file, `.gitignore` included. The human opens each new session in the worktree themselves.

**No shell?** Give the user the same commands, in order, with the root and any given name filled in, and
say you haven't run them. If output or files that you can read already fail a check below, stop at that step:
give only what fixes it, and no `bd worktree create`, not even behind a guard. With no name given you can't know the time, so make
`NAME="session-$(date +%Y-%m-%dT%H-%M-%S)"` the first command and use `"$NAME"` after it; never invent a
timestamp. Never say the worktree exists until you've seen
`git worktree list` show it.

## Steps

1. **Pick the name.** Use the name given with the invocation, if any. Otherwise use the local time:
   `NAME="session-$(date +%Y-%m-%dT%H-%M-%S)"` (for example `session-2026-11-21T14-30-05`). Hyphens stand in
   for the colons because git branch names can't contain `:`.
2. **Check the name before it reaches a shell.** The name becomes a directory, a branch, and part of every
   command below, so a name that could escape any of them is refused, never repaired. Accept it only if it
   matches `^[A-Za-z0-9][A-Za-z0-9._-]*$`, contains no `..`, doesn't end in `.` or `.lock`, and
   `git check-ref-format --branch "$NAME"` succeeds. Otherwise stop, say which rule it broke, and ask for
   another name.
3. **Find the project root.** Session worktrees belong in the main checkout's `.worktrees/`, even when this
   session is itself inside a worktree: `ROOT="$(cd "$(git rev-parse --git-common-dir)/.." && pwd -P)"`.
   Stop and say what's missing if this isn't a git repository, `bd` isn't installed, or `bd where` finds no
   beads workspace. Don't initialise anything. Also stop, saying this layout isn't supported, if
   `git rev-parse --show-superproject-working-tree` prints anything (a submodule) or
   `git -C "$ROOT" rev-parse --show-toplevel` doesn't print `$ROOT` (a separate git dir).
4. **Check `.worktrees/` is ignored.** If `git -C "$ROOT" check-ignore -q ".worktrees/$NAME"` fails, stop
   before creating anything. Without that rule, `bd worktree create` appends a line to `.gitignore` for
   every worktree, which leaves the main checkout dirty and has every parallel session editing the same
   file. Tell the user to add one `.worktrees/` line to `.gitignore`, commit it, and run the skill again.
5. **Refuse collisions.** If `$ROOT/.worktrees/$NAME` exists, or
   `git -C "$ROOT" show-ref --verify --quiet "refs/heads/$NAME"` succeeds, stop and report it. Never reuse,
   overwrite, or remove an existing worktree or branch.
6. **Create it** from the root, always with the full path and an explicit branch:
   `(cd "$ROOT" && bd worktree create ".worktrees/$NAME" --branch "$NAME")`. The subshell keeps this
   session's directory where it was. The branch starts from the main
   checkout's current commit. On failure, show the error and stop.
7. **Verify:** `git -C "$ROOT" worktree list` shows `.worktrees/$NAME` on branch `$NAME`. Report only what
   that output shows.

## Report

- **Path:** `<ROOT>/.worktrees/<NAME>`. **Branch:** `<NAME>`, from `<base branch>` at `<short sha>`.
- **To use it:** open a new terminal, `cd` into the path, and start your agent there.
- **Shared ledger:** every session in these worktrees reads and writes the project's one beads database.
  In Dolt embedded mode each `bd` call takes the same file lock, so parallel orchestrators queue on `bd`
  writes; switch to Dolt server mode for heavy parallel use. Each orchestrator claims its own bead
  (`bd update <id> --claim`) so two sessions never work the same one.
- **When done:** after the branch is merged, run from the project root
  `bd worktree remove .worktrees/<NAME> --merged-into <base branch>`, then `git branch -d <NAME>`. A new
  session branch has no upstream, so `bd worktree remove` needs `--merged-into` to confirm the work landed;
  it keeps the branch, which `git branch -d` then deletes.

## Red Flags

| Thought | Reality |
|---|---|
| "`git worktree add` is quicker" | Use `bd worktree create`; it also runs bd's safety checks. On failure, stop. Don't fall back. |
| "The bare name is fine" | `bd worktree create <name>` lands at `./<name>` in the repo root. Always pass `.worktrees/<name>`. |
| "bd will add the `.gitignore` line itself, so carry on" | One line per session dirties the main checkout. Stop and ask for a single `.worktrees/` rule. |
| "I'll copy `.beads` into the worktree to dodge the lock" | A copied `.beads` splits the ledger, and the orchestrators stop seeing each other's beads. Share it. |
| "The name looks odd, I'll quote or tidy it" | Refuse it and ask. Never escape or rewrite a name yourself. |
| "I'll `cd` in and start the work" | This skill only creates the worktree. The human starts each session. |
