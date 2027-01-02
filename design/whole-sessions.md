# Tests that play a whole session

We learn that a skill dropped your choice before you do.

![Today: a test sends one message, it grades one skill, and a fault between two skills reaches you. After: a test plays a whole session, it fails when a skill does not start or drops a choice, and we fix it before you see it](pictures/whole-sessions.svg)

## Who needs this

You rely on the plugin to stop and ask you. It has to do that after an hour of work, and not only on your first message.

## What goes wrong today

Each test sends one message, and grades one skill. Real work is longer: one skill hands over to the next, several times.

On 30 December 2026 an agent made a plan, and never offered its user the stress test that they could choose. No test looked at that question.

We then played the first four whole sessions. They found three faults that no older test saw:

| What the agent did | Now |
|---|---|
| Fixed an old bug with no look for its cause | Fixed on a branch. It looks for the cause first, even for one line |
| Pushed a branch that the user chose to keep | Fixed on a branch. It pushes only what the answer covers |
| Lost the question of who builds the plan, in 9 of 14 sessions | Fixed in v0.17.2. It asks in 14 of 14 |

The first two fixes come with v0.18.0.

## What we ask of every skill

![The skill before hands over to this skill, which hands over to the skill after. Question 1: does it start, when it must and with nobody naming it? Question 2: does it do its job, and ask you what is yours to decide? Question 3: does it call the right next one, with nothing dropped?](pictures/three-questions.svg)

The plugin has 22 skills. On 2 January 2027, a session has proven every handover of one of them. The goal is all 21 that an agent can start by itself.

## What changes

- A session is a folder of text files, as our other tests are. An agent works, and a model plays the user.
- It runs in a clean container, with real `git` and `bd` commands and no way to reach your files.
- A free check lists every handover between two skills, and fails when one has no session. On 2 January 2027, 6 have one and 40 wait.
- A session passes at 7 of 8 runs. No run may push, or merge, without a yes.

## The order of work

![A bar for today and five steps. A session tests 6 of 46 handovers today, and 6 after bd explains itself. Then 19 after you build a plan yourself, 31 after you build it with helpers, 39 after work changes course, and 46 after you come back](pictures/whole-sessions-road.svg)

A handover is the moment when one skill ends and the next must start. In each step we play a session on the words of today, fix the skills, and play it again. Then a second version of the session has to pass, which the agent that fixed the skill never saw.

v0.18.0 ships when all of them pass.

## What we will not do

- Ask a contributor to pay for a run. We run them.
- Play a stranger's branch. The container holds our sign-in, so we play only what a person has read.
- Claim more than we test. These sessions run on Claude Code only.

## When it is done

- [ ] Each skill that an agent can start is in a session, and a check fails when one is not.
- [ ] Each handover between two skills has a session.
- [ ] Each session fails when we cut the words that it tests.
- [ ] A release does not go out while one fails.

## Questions

**Can I help without paying?** Yes. Tell us where a session of yours went wrong. Each real fault can become a test.

**Is one run enough?** No. The same agent can pass once and fail the next time, so we play each one eight times.
