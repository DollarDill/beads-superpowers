# Ledger Setup: One File, One Command

Read this when you are about to create two or more beads: a plan's epic with its tasks, or new tasks for work that exists. For one bead, use `bd create`.

**1. For a new plan, write the whole plan to `ledger.json` in the plan's workspace.** One node for the epic, one for each task, and one edge for each task that waits for another:

```json
{
  "nodes": [
    {"key": "epic", "type": "epic", "priority": 2, "title": "Epic: <plan-name>",
     "description": "<goal>\nPlan: <plan file path>\nSpec: <spec file path or 'none reachable'>\n\n## Success Criteria\n- <measurable outcome from the plan's Goal>"},
    {"key": "t1", "type": "task", "priority": 2, "parent_key": "epic", "title": "Task 1: <title>",
     "description": "<summary>\n\n## Acceptance Criteria\n- <outcome>"},
    {"key": "t2", "type": "task", "priority": 2, "parent_key": "epic", "title": "Task 2: <title>",
     "description": "<summary>\n\n## Acceptance Criteria\n- <outcome>"}
  ],
  "edges": [
    {"from_key": "t2", "to_key": "t1"}
  ]
}
```

- `Plan:` and `Spec:` are how a later session finds this epic. Keep each on a line of its own.
- An edge reads "`from_key` waits for `to_key`". Give it no `type`: bd accepts a misspelled one without a word, and the order is then lost.
- `key` is a name inside this file. bd makes the real IDs.

**2. Check it, then create it.** bd drops a field that it does not know and only warns, so a warning stops the plan too. For work with no plan, use any temporary folder:

```bash
F="<plan workspace>/ledger.json"
if CHECK=$(bd create --graph "$F" --dry-run 2>&1) && ! grep -qi '^warning' <<<"$CHECK"; then
  bd create --graph "$F" --json
else
  printf '%s\n' "$CHECK" >&2; echo "Nothing was created. Fix the file and run this again." >&2; false
fi
```

It saves everything or nothing, and prints the ID of each key. NEVER create the tasks one at a time to get past an error: fix the file.

**3. Look at the order once:** `bd ready --parent <epic-id>` lists only the tasks that wait for nothing.

## Add tasks to work that exists

The same file and the same command as step 2. Name a bead that exists by its real ID: `parent_id` for its parent, `to_id` for a bead that the new one waits for, `from_id` for a bead that waits for the new one.

```json
{
  "nodes": [
    {"key": "n1", "type": "task", "priority": 2, "parent_id": "<epic-id>", "title": "<title>",
     "notes": "Severity: Important\nConfidence: Confirmed\nEvidence: <file:line>"},
    {"key": "n2", "type": "task", "priority": 2, "parent_id": "<epic-id>", "title": "[spec] <title>",
     "notes": "Severity: Minor\nConfidence: Speculative\nEvidence: none"}
  ],
  "edges": [
    {"from_id": "<blocked-id>", "to_key": "n1"},
    {"from_key": "n2", "to_id": "<task-id>"}
  ]
}
```

- No parent or no order? Leave out `parent_id` or `edges`.
- The dry run does not look up real IDs. The create does, and saves nothing if one is wrong: read its result.
- Knowledge notes go in the same way, with `labels` as a list, `"metadata": {"doc": "<path>"}` and `"defer_until": "2099-01-01T00:00:00Z"`. A date alone is refused.
- Write the file with your file tool, or a here-document with a quoted end word. A title inside double quotes in a shell can run as a command.
