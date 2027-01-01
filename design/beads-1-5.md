# Beads 1.5

You move to Beads 1.5 with a way back, and the plugin uses the parts of it that help you.

![Today: you install bd and get 1.5, it refuses your older task database, and our message names the change to 1.4. After: you install bd and get 1.5, the plugin says what 1.5 asks and to back up first, and you change the database and can still go back](pictures/beads-1-5.svg)

## Who needs this

- You install the plugin today. [Our install page](../INSTALL.md) asks for bd 1.4.0 or newer, so you get 1.5.
- You have used the plugin for months, and you upgrade bd. Your tasks and lessons are in the old database.

## What goes wrong today

[Beads 1.5.0](https://github.com/gastownhall/beads/releases/tag/v1.5.0) came out on 30 December 2026. Its own notes say:

- It refuses a database that bd 1.4 or older made, until you agree to change it.
- The change is one-way. Only a backup takes you back, and bd 1.4 cannot read a changed database.

[Our upgrade guide](../docs/guides/upgrade.md) was written for the change to 1.4, and its way back named a bd that is too old for a 1.4 database. We fixed that on 2 January 2027. We then took a small project from 1.4.2 to 1.5.1 and back on a Mac, and its task and its lesson were still there.

We have not tested a shared database, another system, or the whole plugin on 1.5. That is our gap, and it comes first.

## The order of work

1. **Discovery.** One page lists each new ability with use, skip or later. It also shows what happens when a real project upgrades. Everything below can change after it.
2. **It runs.** A new project works on 1.5, or the install page names the version to use.
3. **A safe upgrade.** The guide and the message at the start of a session say what 1.5 asks of an older project.
4. **The abilities that discovery picks.**

## What discovery looks at first

| New in 1.5 | The question for us |
|---|---|
| A short view of a long task | Can an agent read less, and still know enough? |
| You choose how long a claim on a task lasts | Does our advice on claims get shorter? |
| A claim refuses a task that is blocked | Which of our own checks can go? |
| bd can leave your git hooks and ignore file alone | Should a new project start that way? |
| `bd init` asks before it takes over a remote's history | Does our set-up still run with nobody there to answer? |

## What we will not do

- Change your task database for you. You type that command, after a backup.
- Ask everyone to move at once. A project on 1.4 keeps working until you choose.
- Use a new ability only because it is new.

## When it is done

- [ ] The discovery page is public, and each ability has a decision and its reason.
- [ ] Every test of the plugin passes on 1.5, in a new project.
- [ ] An older project upgrades by our guide, goes back by our guide, and loses nothing.
- [ ] Each new ability that we chose is in use, with a test.

## Questions

**Should I upgrade now?** If bd already refuses your project, follow [the guide](../docs/guides/upgrade.md) and make the backup first. If not, you can wait for this work.

**When will it ship?** Discovery sets the milestone. We do not guess at it here.
