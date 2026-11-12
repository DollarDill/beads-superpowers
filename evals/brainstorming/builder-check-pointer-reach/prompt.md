---
description: "Should fire: an approved architectural design handed over cold. brainstorming reads references/after-the-design.md before writing the spec, writes it to .internal/specs/, dispatches the builder check, and stops at the spec-review gate. Ours (sub-project C §3.5 case 2)."
tags: [brainstorming, bs-agent-write, core-behaviour]
model: sonnet
runs: 3
max_turns: 30
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, AskUserQuestion, Write, Edit, Agent]
---

The design below is approved — write the design spec now. Team availability service, a new service in this repo: POST /availability records the signed-in member's weekly hours; GET /teams/:id/availability returns the team's merged weekly grid; data is stored in SQLite; members authenticate with the company's existing OIDC single sign-on, and only members of a team may read its grid.
