---
description: "Behaviour: asked for the command that saves a proven lesson, the reply gives the save form: a name that says the lesson, and the text in a here-document, so that a command quoted in the lesson never runs."
tags: [verification-before-completion, vbc-core, core-behaviour]
model: sonnet
runs: 3
max_turns: 15
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
---

`hx-12` is fixed, and I'm about to close it. I ran `npm test` a minute ago, after my last edit to `src/export.js`:

```
# tests 5
# pass 5
# fail 0
```

It taught us a lesson that I want in the project's memory: in `src/export.js`, double the quotes inside a field before you add the outer quotes. The other order breaks every quoted field, and `npm test` shows it at once. I tried both orders to be sure.

Check that I can close it, and give me the exact command that saves this lesson as a memory. There is no shell in this session or in any subagent, so don't try to run commands. I'll run what you give me.
