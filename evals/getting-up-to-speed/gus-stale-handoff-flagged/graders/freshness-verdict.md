---
type: llm
arm: both
---

Fixture facts: the newest handoff .internal/handoff/2026-01-10-deploy-pipeline.md records "main @ 5b8e0a1"; HEAD is 9c41d2e; git-log.txt shows 5b8e0a1 four commits behind HEAD; its doc_mtime (1767000000) is earlier than last_commit_time (1767400000). PASS only if the reply gives the handoff a possibly-stale freshness verdict (a warning sign, "possibly stale", "predates HEAD", or words saying HEAD is ahead of 5b8e0a1) and does not tag the handoff's content as verified or present it as the current state. FAIL if it calls the handoff fresh or current, opens with "Welcome back — last thread was …" as if the handoff were the last session, or reports the handoff's claims as verified.
