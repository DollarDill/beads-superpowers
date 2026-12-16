# Manual verification

Checks no automated suite can prove — auth-gated or interactive — run by hand.
`just check` proves the shipped manifests, hooks and skills are well-formed; it does
NOT prove a hook fires inside a live harness.

| Check | Harness | How |
|---|---|---|
| SessionStart fires + curated beads context injects | Claude Code | new session in a bd repo → context shows "## Issue Tracking (bd)" |
| Duplicate-hook notice is visible | Claude Code, Cursor | register bd's own hook (`bd setup claude` / `bd cursor-hook`) → new session shows the one-line notice naming the remedy |
| No SessionStart hook by design (matches upstream); skills discovered natively; agent runs bd prime | Codex | marketplace add + install delivers every skill; new session shows no hook — last verified live: codex-cli 0.142.5, 2026-07-06 (re-verify: beads-superpowers-sbj0l) |
| Plugin bootstrap + compaction re-injection | OpenCode | new session; then compact → re-injection |
| `pre_llm_call` bootstrap injection | Hermes Agent | new session → first turn carries the bootstrap + beads context |
| Native plugin install works at all | Antigravity, Droid | auth-gated — run its README install command from a logged-in CLI |
| Windows polyglot hook (`hooks/run-hook.cmd`) | Claude Code on Windows | out of suite scope — see `.internal/windows/` |
