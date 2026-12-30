---
name: using-git-worktrees
description: Use when starting feature work that needs isolation from current workspace or before executing implementation plans - creates isolated git worktrees with smart directory selection and safety verification
---

# Using Git Worktrees

## Overview

Git worktrees are isolated workspaces that share one repository, so you can work on several branches at once.

**Announce at start:** "I'm using the using-git-worktrees skill to set up an isolated workspace."

## Iron Law: Use `bd worktree`, NOT `git worktree`

```
ALWAYS use bd worktree commands. NEVER use raw git worktree commands.
```

**Why:** `bd worktree create` creates the git worktree with a new branch, and also:
- Shares the main repo's beads database, found through the git common directory (no redirect file needed), so issue state is the same in every worktree
- Adds the worktree path to `.gitignore` when it is inside the repo root
- Runs safety checks

Raw `git worktree add` misses the `.gitignore` setup and the safety checks. The one exception is another repository of the same plan that has no beads (see A Plan That Changes Several Repositories).

| Action | Use This | NOT This |
|--------|----------|----------|
| Create worktree | `bd worktree create .worktrees/<name>` | ~~`git worktree add`~~ |
| List worktrees | `bd worktree list` | ~~`git worktree list`~~ |
| Remove worktree | `bd worktree remove .worktrees/<name> --merged-into <base-or-epic-branch>` | ~~`git worktree remove`~~ |
| Worktree info | `bd worktree info` | ~~(no equivalent)~~ |

> **Your harness has its own worktree tool** (such as `EnterWorktree` in Claude Code)? In a project without beads, it is a viable alternative. In a beads project, the Iron Law above takes precedence: `bd worktree create` is mandatory, because the native tool does not handle database sharing or `.gitignore`.

## Directory Selection

Always create worktrees under `.worktrees/` in the project root:

- Run `bd worktree create .worktrees/<name>`
- **Trap:** the bare-name form (`bd worktree create <name>`) creates at `./<name>`, cluttering the repo root. Always pass the full path
- If your project's CLAUDE.md names a different preferred worktree directory, pass that path instead

## Safety Verification

Check that `bd worktree create` added the path to `.gitignore`:

```bash
git check-ignore -q <worktree-path> 2>/dev/null
```

**If NOT ignored** (rare): add the path to `.gitignore` and commit.

## Pre-Flight Checks

Run these checks BEFORE creating any worktree.

### Detect Existing Worktree Isolation

Check whether you are already inside a worktree:

```bash
GIT_DIR=$(cd "$(git rev-parse --git-dir)" 2>/dev/null && pwd -P)
GIT_COMMON=$(cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)
if [ "$GIT_DIR" != "$GIT_COMMON" ]; then
  echo "WARNING: Already inside a worktree."
fi
```

If already in a worktree, warn and ask via your structured question tool whether to proceed (creating a nested worktree) or abort.

### Submodule Guard

Check whether you are inside a git submodule:

```bash
SUPERPROJECT=$(git rev-parse --show-superproject-working-tree 2>/dev/null)
if [ -n "$SUPERPROJECT" ]; then
  echo "WARNING: Inside a git submodule. Worktrees behave unpredictably here."
fi
```

If inside a submodule, warn and **stop**. Do NOT create worktrees inside submodules.

### Consent Flow

- **User-initiated** (manual worktree creation): Ask via your structured question tool before creating: "I'd like to create a worktree at `<path>`. Proceed?"
- **Dispatched by subagent-driven-development**: Consent is implicit, because the orchestrator authorized worktree creation. Skip the prompt.

## Creation Steps

### 0. Claim the bead first

Before creating the worktree, claim the issue you're about to work on. This prevents ownerless work: you own the bead before any environment exists.

```bash
bd update <issue-id> --claim
```

> **`--claim` consent boundary.** Claim the specific bead you are about to work on (`bd update <id> --claim`, above). The autonomous take-next form `bd ready --claim` is NOT this skill's pattern and is FORBIDDEN wherever the user picks the work: the consent gate binds even when this skill is not loaded.

### 1. Create Worktree with `bd worktree create`

```bash
# Standard: creates a worktree at .worktrees/<name> with matching branch
bd worktree create .worktrees/<feature-name>

# With explicit branch name
bd worktree create .worktrees/<feature-name> --branch <branch-name>

# Then cd into it
cd .worktrees/<feature-name>
```

### 2. Run Project Setup

Auto-detect and run appropriate setup:

```bash
# Node.js
if [ -f package.json ]; then npm install; fi

# Rust
if [ -f Cargo.toml ]; then cargo build; fi

# Python
if [ -f requirements.txt ]; then pip install -r requirements.txt; fi
if [ -f poetry.lock ] || grep -q '^\[tool\.poetry[].]' pyproject.toml 2>/dev/null; then poetry install; fi

# Go
if [ -f go.mod ]; then go mod download; fi
```

### 3. Verify Clean Baseline

Run tests to ensure worktree starts clean:

```bash
# Examples - use project-appropriate command
npm test
cargo test
pytest
go test ./...
```

**If tests fail:** Report failures, then **use your structured question tool** to ask:
  Question: "Baseline tests failing in worktree (<N> failures). How should I proceed?"
  Options: "Investigate failures" (debug before starting feature work), "Proceed anyway" (start implementation despite pre-existing failures)
  A skipped, dismissed, or auto-resolved answer is not consent: stop and ask in plain text.

**If tests pass:** Report ready.

### 4. Report Location

```
Worktree ready at <full-path>
Tests passing (<N> tests, 0 failures)
Ready to implement <feature-name>
```

## A Plan That Changes Several Repositories

Every command here acts on the repository of the current directory, so name the repository each time.

1. **List them.** Take the repositories from the plan. If a task does not make its repository clear, ask before you create anything.
2. **One worktree in each repository that the plan changes, with the same branch name.** A repository that only holds the plan needs none. NEVER start on `main` or `master` in any of them without your human partner's explicit consent.
   - Go into the repository first. `bd worktree create <path into another repository>` makes a worktree of the repository you are standing in, not of that one.
   - If `bd where` finds a workspace there, use `bd worktree create`, as above.
   - If it finds none, use `git worktree add .worktrees/<name> -b <branch>`, once `git check-ignore -q .worktrees/<name>` passes. If it fails, add `.worktrees/` to that repository's `.gitignore` and commit it on the new branch, not on `main`. NEVER run `bd init` there, and NEVER point `BEADS_DIR` at the plan's database to get past it.
3. **One task list.** The epic and every task stay in the beads of the repository that holds the plan. Run `bd` from there. A dependency on a task ID in another database does not hold a task back.
4. **Each task's commits are in its own repository.** Record BASE there: `git -C <repo-worktree> rev-parse HEAD`. Build its review package with `review-package -C <repo-worktree> <absolute plan path> <BASE> HEAD <plan workspace>/review-<repo>-<task>.diff`.
5. **One final review reads them all.** Build one package for each repository, and give the reviewer every one, so that a mismatch between two repositories is found.

`beads-superpowers:finishing-a-development-branch` finishes each repository.

## Multiple Worktrees for Parallel Subagents

When Subagent-Driven Development runs independent tasks in parallel, the **orchestrator** creates and manages multiple worktrees. Subagents never create or destroy worktrees: they receive a path and work within it.

**Pattern:**

```bash
# 1. Orchestrator creates epic worktree (once)
bd worktree create .worktrees/<epic-name>

# 2. For each parallel task (max 5 concurrent):
bd worktree create .worktrees/<task-name> --branch feature/<epic>/<task>

# 3. Subagent receives path in its prompt:
#    "Work from: <task-worktree-path>"

# 4. After task passes review, orchestrator merges and cleans up:
cd .worktrees/<epic-name>
git merge feature/<epic>/<task>
bd worktree remove .worktrees/<task-name> --merged-into <epic-branch>   # the epic worktree's branch; bd verifies the merge landed
```

**Constraints:**
- Maximum 5 concurrent task worktrees (resource limit)
- Orchestrator manages the full lifecycle: subagents never run `bd worktree` commands
- All task worktrees branch from the same HEAD commit (created before any subagent commits)
- After merge, run the full test suite on the epic worktree to catch integration issues

**See also:** `beads-superpowers:subagent-driven-development` → `../subagent-driven-development/references/batching.md` for the full orchestration flow.

## Quick Reference

| Situation | Action |
|-----------|--------|
| Creating a worktree | `bd worktree create .worktrees/<name>` (handles path + .gitignore) |
| Different directory preferred by project CLAUDE.md | pass that path the same way |
| Directory not ignored | Add to .gitignore + commit (edge case) |
| Tests fail during baseline | Report failures + ask |
| No package.json/Cargo.toml | Skip dependency install |
| Parallel subagent work | Create one `bd worktree` per task, orchestrator manages lifecycle (max 5) |
| Working across worktrees | `bd -C .worktrees/<name> ready` runs bd in a worktree without cd |
| Permission error on worktree create | Sandbox blocks writes outside the repo: fall back to working in place, and say so explicitly. If this happens during a parallel batch, run the remaining tasks sequentially. Never parallel-dispatch into the shared tree |

## Example Workflow

```
You: I'm using the using-git-worktrees skill to set up an isolated workspace.

[Create worktree: bd worktree create .worktrees/auth --branch feature/auth]
  Created worktree at .worktrees/auth
  Beads database shared via git common directory
  Added to .gitignore
[cd .worktrees/auth]
[Run npm install]
[Run npm test - 47 passing]

Worktree ready at /Users/jesse/myproject/.worktrees/auth
Tests passing (47 tests, 0 failures)
Ready to implement auth feature
```

**Capture what you learned.** At close, save proven insights that hold next month. Never save guesses, one-offs, or secrets (tokens, keys, PII: every later session reads them). No word such as token or key in the name: the start hides it. Name taken? Nothing is saved: pick another, or merge every fact and run only the second command. Ask before dropping one.

```bash
bd recall <kind>-<what-it-says> || # lesson, root-cause, pattern, correction, preference
{ bd remember --key <kind>-<what-it-says> -- "$(cat)"; } <<'LESSON'
<insight, no LESSON line>
LESSON
```

## Red Flags

**Never:**
- Use raw `git worktree` commands. ALWAYS use `bd worktree`. If you catch yourself typing `git worktree`, stop and use `bd worktree` instead
- Create worktree without verifying it's ignored (project-local): worktree contents get tracked, pollute git status
- Skip baseline test verification, or proceed with failing tests without asking: you can't distinguish new bugs from pre-existing issues
- Assume directory location when ambiguous, or skip CLAUDE.md check
- Hardcode setup commands: this breaks on projects using different tools

**Always:**
- Use `bd worktree create` / `bd worktree list` / `bd worktree remove`
- Let `bd worktree create` handle path and `.gitignore`
- Auto-detect and run project setup from project files (package.json, etc.)
- Verify clean test baseline; report failures and get explicit permission to proceed

## Integration

**Invoked by:** Any task needing workspace isolation, or user on-demand.

**Required by:**
- **subagent-driven-development**: must create worktree before delegating to implementer subagents.
- **executing-plans**: workspace isolation before starting plan execution.

**Pairs with:** **subagent-driven-development**: parallel batch mode creates multiple worktrees (one per task) for concurrent subagent execution.
