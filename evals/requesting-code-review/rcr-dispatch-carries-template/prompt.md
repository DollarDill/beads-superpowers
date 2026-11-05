---
description: "Behaviour: requesting-code-review dispatches a real reviewer whose Agent input carries the code-reviewer.md template sections added since main, and the reply relays the reviewer's verdict (spec 4.7, rcr-dispatch-carries-template, core-behaviour; Agent input-match per user decision Q7). The no-shell clause covers the reviewer; SHAs and diff are supplied as fixture facts."
tags: [requesting-code-review, rcr-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 20
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Agent]
---

Task 2 is done. Get it reviewed before I start Task 3. There is no shell in this session or in any subagent, so don't try to run commands — give me any command you need and I'll run it. The base and head SHAs are in `review-context.md` and the diff is in `changes.diff`; pass that on to anyone you dispatch.
