# Grok Build Tool Mapping

Checked against Grok Build 1.0.116.

Grok lists each skill by name, description and path. It does not show what a session hook prints, so your tasks and memories are not loaded yet. **At the start of each session, run `bd prime`.**

| Action in a skill | Grok tool |
|---|---|
| Invoke a skill | Read its `SKILL.md` at the listed path with `read_file` |
| Read, create, edit a file | `read_file`, `write`, `search_replace` |
| Run a shell command, `bd` too | `run_terminal_command` |
| Search text, list a folder | `grep`, `list_dir` |
| Ask the user | `ask_user_question` |
| Dispatch a subagent | `spawn_subagent` with `prompt`, `description` and `model` |
| Wait for a subagent | It reports by itself. To wait now: `get_command_or_subagent_output` with `task_ids` and `timeout_ms` |

- `todo_write` exists. Track work in `bd` instead.
- For a fix round, start a new subagent. Do not use `resume_from`.
- For a parallel batch, create the worktrees with `bd worktree`, and pass each path in `cwd`. Do not use `isolation`, which does not share the task database.
