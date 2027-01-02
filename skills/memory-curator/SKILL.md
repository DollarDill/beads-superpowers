---
name: memory-curator
description: Use when asked to clean up, merge or tidy the memories, or when the session start says that the names no longer all fit. Triggers on "curate memories", "clean up memories", "memory sweep".
---

# Memory Curator

Merge, rename and prune the memories, so that each one is worth reading and its name says what it holds.

**Announce at start:** "I'm using the memory-curator skill to consolidate and structure the memory store."

## When to Use
- The user asks to clean up, merge or tidy the memories.
- The session start says that the names no longer all fit, and the user says yes to its offer.

Not in the middle of a task: run at a clean stopping point.

## Memory taxonomy
The first word of a name is the kind. It decides the store and what happens to the memory.

| Name | Store | What happens to it |
|---|---|---|
| `lesson-`, `root-cause-`, `pattern-` | memory | Stays. Merge near-duplicates |
| `correction-` | memory | Stays. It replaces a wrong memory |
| `preference-` | memory | Stays. It is what the user asked for |
| `continuation-<date>-<HHMM>-<topic>` | memory | Keep the newest only |
| Research, design and decision notes | **deferred knowledge-bead** | Move out. `bd supersede` on replacement |
| Records of finished work (done, cleanup, review) | memory, then none | Save the lasting fact, then retire the record |

**Routing definitions:**
- Research, design and decision notes = a **pointer** whose detail lives in a doc/ADR you would re-open when relevant. Loading it every session wastes context.
- `lesson` / `root-cause` / `pattern` / `correction` / `preference` = a **standalone, actionable rule** you want surfaced *unprompted* so you don't repeat a mistake (e.g. "bd worktree default path is ./<name>, not .worktrees/"). Stays a memory.
- **Escape hatch:** if a research/design item is genuinely a standalone reusable rule, name it `lesson-` or `pattern-`. You change the *name*, never the store directly.

Map any other first word to the nearest kind: `bug`→`root-cause`, `sdd`→`lesson`, `docs`→`pattern`,
`stress-test`→a design note, `upstream`→a research note. If none fits, ask. Don't invent.
How-to and workflow live in the **skills**: flag such an item for a skill, and don't store it.

## The name
- It says the lesson: `lesson-run-database-tests-one-at-a-time`, never `note-7` or a date alone.
- It holds only letters, digits, dots, hyphens and underscores.
- It holds no word such as token, password, secret, credential, cookie or key, and does not end in key, pass,
  auth or sid. The session start hides the text of such a memory, or all of it.

## Beads-native knowledge store

Reference-class memories (`research`/`design`/`decision`) live as **deferred knowledge-beads**, not in the memory store. A deferred bead is never auto-injected at session start, so pointers stay out of every session's context but keep persistence and Dolt sync.

- **Bead:** `status=deferred` with a far-future `--defer 2099-01-01`, never `closed` (`bd gc` deletes closed beads after 90 days). `issue_type` matches the subtype (`research`/`design`/`decision`). Every knowledge-bead also carries the class-marker label `kb` plus 1–3 topic labels from the controlled vocabulary (`scripts/kb-label-vocab.txt`).
- **Body:** the research doc / ADR stays on disk as the source of truth; the bead is the queryable index/pointer via `metadata.doc` (display-only), with a distilled summary as the description:

  ```bash
  printf '%s' "<distilled summary: what this note establishes>" | \
  bd create "<one-line summary>" -t <research|design|decision> -l kb,<topic-labels> \
    --defer 2099-01-01 --metadata "$(jq -nc --arg d "<doc-path>" '{doc:$d}')" --body-file - --silent
  ```

- **Retrieval:** `bd list --label <topic> --status all` (topic) and `bd search "<kw>" --status all` (keyword). Never use metadata filters (broken in `bd`) or `find-duplicates`.
- **Lifecycle:** `bd supersede <old> --with <new>` on replacement. The superseded bead closes and decays, and the live pointer stays deferred.
- **Move-out invariant (curator route step):** write the deferred knowledge-bead → **verify** (`bd show <id>` returns it) → **then** forget the memory (forget block). Never forget first. Several notes go in one file with one command (`../executing-plans/references/ledger-setup.md`): then `bd show` each new ID before you forget its memory. Existence-check before writing (idempotent re-run). Run the secret/PII scan on the body first: **flag for removal, never relocate** a secret into a bead.
- **Aging path:** a memory that is now only background can retire into a deferred knowledge-bead too, not just a tombstone. The same move-out invariant applies (write → verify → forget): never leave a copy in both stores.

## The sweep
One pass over the session (in context) and the store. Output: a **reviewed** list of commands.
Propose the least destructive changes first (renames, merges, exact duplicates). Cross-cluster consolidation
and pruning come after, and only where clearly safe.

1. **Gather:** `bd memories --json` for the full store; `bd dolt status` to record the pre-sweep
   state for rollback.
   Done when: the full memory list and the pre-sweep Dolt state are both captured.
2. **Extract:** pull salient, self-contained, date-grounded facts from the session; give each a kind and a name.
   Store a fact ONLY if it carries checkable evidence (cited `file:line`, passing test, command output, closed
   bead, or the user's own words for a preference), the same bar as Agent-Filed Bead Discipline in
   `verification-before-completion`. No evidence: drop it. This bar is for new facts, and removes no
   memory from the store. **Never persist secrets, credentials, tokens, keys, or PII**: the session hook
   injects curated memories into every future session (the full store via `bd prime`) and Dolt history outlives `bd forget`.
   Done when: every extracted fact has a name and its evidence, or is dropped or flagged for a skill.
3. **Reconcile:** skip what is already present, and use the commands below for the rest.
   - **ADD** a new fact with the save block.
   - **UPDATE** a same-topic memory in place. If its name holds other characters than "The name" allows, it can run
     as a command: rename it first. Go on only if that prints "Renamed". Then run only the save block's
     second command, from `{` on, under the memory's own name, with every fact of both texts
     (never silently shrink). Read it back with `bd recall`, then tombstone the other memory.
   - **RENAME** a memory whose name is unclear, with the rename block. A new name shows a hidden text
     in full, so rename that only if it is a sentence with no value in it. In doubt, the credential rule below applies.

   Done when: every extracted fact is added, merged, or skipped, and every unclear name has a new one
   or is left, with the reason.
4. **Consolidate:** collapse a themed cluster of records into one lasting memory whose text names its sources,
   and only then retire the cluster. Never drop a record that still holds an un-consolidated fact.
5. **Forget:** soft-tombstone a superseded memory rather than delete it: the session start leaves it out, and
   you can undo it if the supersede was wrong. Records are the prune-first *candidates*, but never
   retire the most-recent `continuation-` / active handoff. Forget for good only an exact
   duplicate (rename block), a superseded memory whose facts are all in the new one, or true noise, each with a
   cited reason.

## The commands
**Save.** Name taken? Nothing is saved, and it prints the text that holds the name: pick another, or merge.

```bash
bd recall <kind>-<what-it-says> || # lesson, root-cause, pattern, correction, preference
{ bd remember --key <kind>-<what-it-says> -- "$(cat)"; } <<'LESSON'
<insight, no LESSON line>
LESSON
```

**Rename.** The old name goes only when the new one holds the same text. No "Renamed"? Run `bd recall` on the new
name. Another text: pick another name. The same text, no memory, or an error: run the block once more. Still no
"Renamed": stop, and tell the user.
For an exact duplicate, give the name to keep as `new`.

```bash
old='<old-name>' new='<new-name>'
text=$(bd recall -- "$old") && [ "$old" != "$new" ] &&
{ held=$(bd recall -- "$new" 2>&1) || [ "$held" != "No memory with key \"$new\"" ] ||
  bd remember --key "$new" -- "$text"; } &&
[ "$(bd recall -- "$new")" = "$text" ] && bd forget -- "$old" >/dev/null && echo Renamed
```

**Tombstone.** The mark must open the text, once.

```bash
old='<old-name>' new='<new-name>'
text=$(bd recall -- "$old") && case $text in '['[Ss][Uu][Pp][Ee][Rr][Ss][Ee][Dd][Ee][Dd]*) ;; *)
bd remember --key "$old" -- "[superseded <YYYY-MM-DD> by $new] $text" ;; esac
```

**Forget.** Always drop the output: `bd` prints the text that it forgets, which may be a credential.

```bash
bd forget -- '<old-name>' >/dev/null
```

Keep the single quotes: a stored name can hold a command. If it holds a single quote, leave it and tell the user.

## Iron rule: propose, then apply
This mutates the store injected into every future session (curated by the session hook, in full via
`bd prime`), and a bad run corrupts the context layer invisibly. So:

- Emit the full planned command list (every ADD / UPDATE / RENAME / CONSOLIDATE / FORGET with a one-line reason)
  and get the user's approval before running ANY of it. The on-demand sweep is always dry-run-first.
- Surface the pre-sweep Dolt state (step 1) as the rollback path.
- Name a memory that may hold a credential, and never repeat its value or rename it. Propose to save any fact
  without the value, then drop the memory with the forget block. Tell the user to change the credential, as
  Dolt history keeps it.
- Apart from that, forget only an exact duplicate, a superseded memory whose facts are all in the new one, or true
  noise, each with a cited reason.

## Red Flags
| Thought | Reality |
|---------|---------|
| "I'll just apply the merges" | Propose the list; the user approves first. Never mutate silently. |
| "This memory is probably fine to store" | No cited evidence → it doesn't meet the bar. Drop it. |
| "There might be a token in here, but it's internal" | Redact or skip. Never persist secrets/PII. |

## Beads Integration
```bash
bd create "Memory curation: <session/sweep>" -t chore
# after the user approved + you applied:
bd close <id> --reason "Curated: <N added, M updated, K consolidated, J forgotten>; pre-sweep Dolt <ref>"
```
Run this as the session/ledger-owning agent; a dispatched single-task subagent does not.

## Integration
**Pairs with:** `verification-before-completion` (the evidence bar) and `getting-up-to-speed`
(names stale memories; this skill owns curation).
