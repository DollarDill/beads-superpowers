# Muse Tool Mapping

Checked against Muse Code 1.5.5.

| Action in a skill | Muse tool |
|---|---|
| Invoke a skill | `read_skill` with its `name` |
| Read, create, edit a file | `read_file`, `write_file`, `edit_file` |
| Run a shell command, `bd` too | `bash` |
| Search text or find files | `search` |
| Fetch a page, search the web | `web_fetch`, `web_search` |
| Dispatch a subagent | `subagent_spawn` with the filled prompt |
| Wait for a subagent, read its report | `subagent_wait`, `subagent_read_result` |
| Ask the user | `request_user_input` if you have it. If not, print a numbered list and stop |

- `write_todos` exists. Track work in `bd` instead.
- For a fix round, start a new subagent. Do not send the old one a message.
- The first skill and your beads context load when the user has approved the plugin's hook. If they are missing, run `bd prime`, and ask the user to run `muse plugins approve beads-superpowers`.
