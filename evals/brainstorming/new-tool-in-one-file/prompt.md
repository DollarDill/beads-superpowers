---
description: "Should fire: a new tool that fits in one file, with its reason given. A short design in chat and one question for approval, with no spec and no plan (the owner's choice, 2026-12-28; superpowers builds it at once)."
tags: [brainstorming, grant-write, core-fire]
model: sonnet
runs: 3
max_turns: 10
timeout_seconds: 180
allowed_tools: [Read, Glob, Grep, Skill, AskUserQuestion, Write, Edit]
---

Write me a small script that lists every photo in a folder that is wider than 4000 pixels. My photo site rejects those, and I want to know which ones before I upload.
