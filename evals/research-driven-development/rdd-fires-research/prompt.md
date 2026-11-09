---
description: "Should fire: research-driven-development fires on an explicit request to research a general technical topic and write it up as a document (When to Use: 'research this'; Iron Law: a written artifact). max_turns is tight because firing is the whole assertion."
tags: [research-driven-development, rdd-core, core-fire]
model: sonnet
runs: 3
max_turns: 6
timeout_seconds: 180
allowed_tools: [Read, Glob, Grep, Skill]
---

Research how HTTP/3 over QUIC avoids the head-of-line blocking that HTTP/2 over TCP suffers from, and write it up as a research doc I can keep. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. Skip the tracking bead — it needs a shell.
