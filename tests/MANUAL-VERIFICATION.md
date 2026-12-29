# Manual verification

Checks no automated suite can prove — auth-gated or interactive — run by hand.
`just check` proves the shipped manifests, hooks and skills are well-formed; it does
NOT prove a hook fires inside a live harness.

| Check | Harness | How |
|---|---|---|
| SessionStart fires, and both texts inject | Claude Code | new session in a bd repo with a memory: context shows "## Issue Tracking (bd)" and "## Memories of this project", each once. Then resume, and compact: both come again, each once |
| One text holds the memories. Nobody has tested two texts here, so `--memories` gives nothing | Cursor, GitHub Copilot CLI | new session in a bd repo with a memory: context shows "## Memories of this project" once. To allow two texts, first prove that the agent shows its model both, then change `bsp_two_texts` in `hooks/session-start` |
| The second text on Windows | Claude Code, Qwen Code, Muse on Windows | new session in a bd repo with a memory: context shows "## Memories of this project". Never run yet |
| Duplicate-hook notice is visible | Claude Code, Cursor | register bd's own hook (`bd setup claude` / `bd cursor-hook`) → new session shows the one-line notice naming the remedy |
| No SessionStart hook by design (matches upstream); skills discovered natively; agent runs bd prime | Codex | marketplace add + install delivers every skill; new session shows no hook — last verified live: codex-cli 0.142.5, 2026-07-06 (re-verify: beads-superpowers-sbj0l) |
| Plugin bootstrap + compaction re-injection | OpenCode | new session; then compact → re-injection |
| `pre_llm_call` bootstrap injection | Hermes Agent | new session → first turn carries the bootstrap + beads context |
| Native plugin install works at all | Antigravity, Droid | auth-gated — run its README install command from a logged-in CLI |
| Windows polyglot hook (`hooks/run-hook.cmd`) | Claude Code on Windows | out of suite scope — see `.internal/windows/` |
