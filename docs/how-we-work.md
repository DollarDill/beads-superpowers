---
sidebar:
  order: 3
description: How an idea becomes a release, how the work is tracked in public, and where to talk to us.
---

# How we work

Anyone can see what we plan, what we work on, and what they can take. We shape an idea together before anyone builds it, so that nobody's work is wasted.

![Seven steps. A bug, or a change that you made, goes to Triage, where a person looks at it. An idea is shaped in Discussions. A yes moves it to Backlog, then Ready, In progress, In review and Done. The next release names everyone who helped](assets/how-we-work.svg)

## From an idea to a release

| What you have | Where it starts |
|---|---|
| Something broke | [The short form](https://github.com/DollarDill/beads-superpowers/issues/new?template=bug_report.yml). We try to repeat it |
| An idea | [Ideas](https://github.com/DollarDill/beads-superpowers/discussions/new?category=ideas). We shape it together, and then it becomes an issue |
| A small fix | [A pull request](../CONTRIBUTING.md). You do not need to ask first |
| A question | [Questions and answers](https://github.com/DollarDill/beads-superpowers/discussions/new?category=q-a) |
| A security problem | [In private](../SECURITY.md) |

A big piece of work starts with discovery: what people need, what exists, and what it costs. We publish what we find, and then agree the parts.

## How the work is tracked

All of it is on [the board](https://github.com/users/DollarDill/projects/1).

| Type | Means |
|---|---|
| Epic | One big outcome. It holds features, tasks and bugs |
| Feature | Something new that a user can do |
| Bug | It does not do what we say it does |
| Task | One piece of work that one person can finish |

| On the board | Means |
|---|---|
| Triage | A new bug or a change that someone made. We have not decided yet |
| Backlog | Agreed, and not ready to start |
| Ready | Anyone can take it. Write "I'll take this" on the issue |
| In progress | Someone works on it. After two quiet weeks, we ask if it is free again |
| In review | A pull request is open |
| Done | Merged into `dev`, for the next release |

| Priority | Means |
|---|---|
| P0 | Now. People are blocked or at risk |
| P1 | For the next release |
| P2 | After that |
| P3 | It would be nice |

- Size goes from XS, under an hour, to XL, which we split into smaller issues first.
- A milestone is the release that an issue is for. It makes no promise of a date.
- `good first issue` needs no knowledge of the project. `help wanted` is work that we will not get to soon.

## How we release

1. Work collects on `dev`, which is always fit to release.
2. We run every test, with real agents too.
3. Dillon ships it. Each release says what changed for you, and names everyone who helped.

A security fix does not wait for the next release.

## Where to talk

- On the issue, when it is about that piece of work. Everyone can then follow it.
- In [Discussions](https://github.com/DollarDill/beads-superpowers/discussions), for all else. [Get help](../SUPPORT.md) has each way in.
- On [the Discord](https://discord.gg/WPq95Z5acd), to hang out. Building something that has nothing to do with this plugin? [Show us](https://github.com/DollarDill/beads-superpowers/discussions/new?category=show-and-tell) too, and we help you spread the word.
- A person replies, usually within a day.

What an issue must show before it goes public: [our bar](our-bar.md).

Next: [send a change](../CONTRIBUTING.md), or see [who decides](../GOVERNANCE.md).
