# Fresh Ledger Setup

Read this when no epic for this plan exists yet and you are creating the ledger: the epic, its tasks and their order, from one file.

**1. Write the whole plan to `ledger.json` in the plan's workspace.** One node for the epic, one for each task, and one edge for each task that waits for another:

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

**2. Check it, then create it.** bd drops a field that it does not know and only warns, so a warning stops the plan too:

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
