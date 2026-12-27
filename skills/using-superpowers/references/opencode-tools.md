# OpenCode Tool Mapping

OpenCode 1 and OpenCode 2 name some tools differently. Look at your own tool list to see which you have.

| Action in a skill | OpenCode 1 | OpenCode 2 |
|---|---|---|
| Dispatch a subagent | `task` with `subagent_type: "general"` | `subagent` with `agent: "general"`, `description` and `prompt` |
| Invoke a skill | `skill` with `name` | `skill` with `id` |
| Run a shell command, `bd` too | `bash` | `shell` |
| Ask the user | `question` | `question` |

Skill names have no prefix here: for `beads-superpowers:brainstorming`, load `brainstorming`.

In OpenCode 2 a subagent runs in the background and sends its result by itself. For a fix round, start a new one. Do not continue the old `sessionID`.

## Subagent dispatch

OpenCode supports custom subagents via `.opencode/agents/` (Markdown with YAML frontmatter).
Built-in types: Build (primary), Plan (primary), General (subagent), Explore (subagent, read-only).

When a skill says to dispatch an agent via a prompt template:

1. Find the skill's prompt template file (e.g., `code-reviewer.md`,
   `task-reviewer-prompt.md`)
2. Read the prompt content
3. Fill any template placeholders (`{BASE_SHA}`, `{WHAT_WAS_IMPLEMENTED}`, etc.)
4. Use `@agent` mention or the tool above to dispatch with the filled content

| Skill instruction | OpenCode equivalent |
|-------------------|---------------------|
| `Subagent (general-purpose):` with template from `code-reviewer.md` | Dispatch a subagent with template content |
| `Subagent (general-purpose):` with inline prompt | Dispatch a subagent with the same prompt |

## Environment detection

Skills that create worktrees or finish branches should detect their
environment with read-only git commands before proceeding:

```bash
GIT_DIR=$(cd "$(git rev-parse --git-dir)" 2>/dev/null && pwd -P)
GIT_COMMON=$(cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)
BRANCH=$(git branch --show-current)
```

- `GIT_DIR != GIT_COMMON` → already in a linked worktree (skip creation)
- `BRANCH` empty → detached HEAD (cannot branch/push/PR)
