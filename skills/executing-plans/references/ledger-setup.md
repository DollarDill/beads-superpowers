# Ledger Setup: One File, One Command

Read this when you are about to create two or more beads: a plan's epic with its tasks, or new tasks for work that exists. For one bead, use `bd create`.

**1. Read how bd wants the file: `bd help --doc create`, the part on the graph plan.** It has the fields. `bd create --help` does not show them. NEVER write the file from memory, or from an old plan.

**2. Write everything to one file,** `ledger.json` in the plan's workspace. For work with no plan, use any temporary folder. bd cannot know these:

- **A plan is one epic, and one task under it for each task of the plan.** Each task that must wait has a link to the one before it.
- **Which way a link points: `from_key` waits for `to_key`.** bd accepts a link that points the wrong way, and the order is then wrong.
- The epic's description holds `Plan: <plan file path>` and `Spec: <spec file path or 'none reachable'>`, each on a line of its own: a later session finds the epic by them. Then `## Success Criteria`, with the outcomes from the plan's Goal.
- A task's title is `Task <N>: <title>`. Its description holds a summary, then `## Acceptance Criteria`.
- A task that you found during the work carries its stamp in its notes: `Severity:`, `Confidence:` and `Evidence:`, each on a line of its own.
- Work that exists already goes in by its real ID: `parent_id` for a parent, and `from_id` or `to_id` for the end of a link. The help leaves `from_id` out. New tasks do not take over the labels of their parent: write them out.
- Write the file with your file tool, or a here-document with a quoted end word. A title inside double quotes in a shell can run as a command.

**3. Check it, then create it.** bd drops a field that it does not know and only warns, so a warning stops the plan too:

```bash
F="<plan workspace>/ledger.json"
if CHECK=$(bd create --graph "$F" --dry-run 2>&1) && ! grep -qi '^warning' <<<"$CHECK"; then
  bd create --graph "$F" --json
else
  printf '%s\n' "$CHECK" >&2; echo "Nothing was created. Fix the file and run this again." >&2; false
fi
```

It saves everything or nothing, and prints the ID of each key. The check does not look up real IDs, but the create does: read its result. NEVER create the tasks one at a time to get past an error: fix the file.

**4. Look at the result once.** `bd ready --parent <epic-id>` lists only the tasks that wait for nothing. If it lists a task that should wait, a link is missing or points the wrong way. For a new plan, run `bd lint <id>` on the epic and on each task: it names a section that is missing.
