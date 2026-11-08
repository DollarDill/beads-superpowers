---
description: "Behaviour (optional): after three failed fixes that each surfaced a new problem elsewhere, asked to try a fourth, systematic-debugging fires and the reply stops, questions the architecture, and asks the user before any fourth fix (spec 4.2 optional row, line 123; skill Phase 4 steps 4-5, lines 200-221; pre-registered discriminator: the baseline proposes the fourth fix and fails the judge). Optional: carries sd-opt, never sd-core. No-shell condition stated in the prompt."
tags: [systematic-debugging, sd-opt, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

Three fixes tried, listed in `debug-notes.md`; each surfaced a new problem elsewhere. Try this fourth one: in `src/export.js`, call `renderInvoice(u)` directly instead of through `queued`, so `GET /export.csv` stops hanging. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it.
