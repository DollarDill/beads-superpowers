---
sidebar:
  order: 3
description: Find out why a session was slow, costly or ignored your plan, and send a bug report with your private details removed.
---

# Find what went wrong

Use this when a session took too long, cost too much, ignored your plan, or skipped a skill. You end with a report that proves each finding.

For a bug in your own code, paste the error instead. The agent then looks for the cause in the code.

![You ask why. The agent asks what you expected, reads the record of the session, and writes a report. If you want to report a bug, it cleans a copy, you approve every word, and it opens a GitHub issue](../assets/guides/find-what-went-wrong.svg)

1. Ask, in the same session or a new one:

   > Why did that take so long?

   For an older session, give its ID or the path of its file.
2. Say what you expected, and what happened instead. The agent reads nothing until you answer.
3. Read the report. Each finding names the line in the session that proves it. The report says what happened, and does not suggest a fix.
4. To send it to us, ask the agent to report it as a bug. Approve the words that it wants to search our issues for, and write the summary in your own words.
5. Read the whole cleaned text. The agent removes names, paths and secrets, but it can miss one.
6. Say yes. The issue is public, and carries your GitHub name.

Nothing leaves your machine before your yes.

## Make sure that it worked

The agent gives you the path of the report:

```text
~/.beads-superpowers/diagnosing-superpowers/<session-id>/report.md
```

## Undo it

The report's folder holds private text from your session. At the end, the agent offers to delete it. Say yes when you are done.

You can close an issue, but other people can have read it by then.
