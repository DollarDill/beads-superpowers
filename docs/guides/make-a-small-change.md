---
sidebar:
  order: 1
description: Ask for a small change to code you already have, approve a short design in the chat, and get tested code with proof.
---

# Make a small change

Use this for a change to code that you already have: a new flag, a small endpoint, a fix in one file. You end with tested code, and the proof that it works.

![You ask for a change. The agent shows a short design in the chat and waits for your yes. It writes a failing test, then the code, runs all of the tests, and asks how to finish. If the work is bigger, it moves to the longer flow](../assets/guides/make-a-small-change.svg)

1. Start a session, and run `getting-up-to-speed`. On Claude Code:

   ```text
   /beads-superpowers:getting-up-to-speed
   ```

2. Ask for the change, and say what it is for:

   > Add a `--json` flag to the export command, so that our nightly script can read the output

3. Read the short design in the chat (B). It names the approach, the files and the tests.
4. Say yes, or say what to change. The agent writes no code before your yes.
5. Wait while it writes a failing test (C), then the code (D). Then it runs all of your tests (E).
6. Choose how to finish (F): merge, open a pull request, or keep the branch.

## If it is not small

The agent says in plain words how big the work is. You can overrule it.

- A new tool that fits in one file counts as small: a short design, and one yes. If it deletes or overwrites data that you already have, handles secrets or sends anything to another system, it does not.
- A new project or a new part of the system follows the longer path: [build a feature](build-a-feature.md).
- If the work turns out bigger halfway, the agent stops and tells you.
- A typo or a rename needs no design.
- A bug starts with its cause. Paste the error, and the agent finds the cause before it changes code.

## Check it worked

The agent shows you the test command and its result. "It should work" is not proof: ask for the output.

To see the finished task:

```bash
bd list --status closed
```

## Undo it

- Before the merge: ask the agent to discard the work. It lists what you will lose, and waits until you type `discard`.
- After the merge: ask it to revert the change.
