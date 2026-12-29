---
sidebar:
  order: 2
description: The five ways that coding agents go wrong, the rule that answers each one, and the evidence behind it.
---

# Why it works

A coding agent is quick, and it fails in ways that repeat. Each rule in this plugin answers one of them.

![Five failures, each with its rule. Coding before anyone agrees: agree the design first. Saying done with no proof: show the proof. Forgetting: keep tasks and lessons. Two agents guessing differently: give the plan one owner. Talking itself out of a rule: write rules with no way out](../assets/understand/why-it-works.svg)

It joins two projects. [Superpowers](https://github.com/obra/superpowers) has the method, and forgets when the session ends. [Beads](https://github.com/gastownhall/beads) remembers, and has no method.

## The evidence

| Row | The rule | What supports it |
|---|---|---|
| 1 | Agree the design first | [A study of over 1,600 agent runs](https://arxiv.org/abs/2503.13657) groups the failures in three. One is poor design of the work, such as an unclear task |
| 2 | Show the proof | The same study: another group is work that nobody checked, or that ended too soon |
| 3 | Keep tasks and lessons | A session keeps nothing by itself. This is a fact of how agents work, not a finding |
| 4 | Give the plan one owner | The same study: the third group is agents that lose or ignore each other's information. [The team behind Devin](https://cognition.ai/blog/dont-build-multi-agents) reports the same from practice |
| 5 | Write rules with no way out | Our own tests, and a hint from research, below |

## What we learned ourselves

- An agent follows a summary, and skips the page. When a skill's description listed its steps, the agent followed the description and missed the rest. Each description now says only when to use the skill.
- An error message can cause a disaster. An agent once [followed one and wiped a database of 247 issues](https://github.com/gastownhall/beads/issues/2363). So you type the commands that cannot be undone.
- A rule needs a test. The skills have tests that put a real agent in the situation, and check what it does.

## What we chose not to do

| We could have | We did not, since |
|---|---|
| Written "consider writing a test" | An agent under pressure takes the way out |
| Let the agents talk to each other | Each one makes choices that the others cannot see |
| Loaded the full text of every memory at the start | The useful ones get lost among the rest |
| Written the method as a program | Plain text works on every agent |

## What is not proven

- No study shows that firm words make a coding agent follow a process. [The nearest one](https://www.pnas.org/doi/10.1073/pnas.2535868123) tested persuasion on requests that AI models normally refuse. Appeals such as authority raised agreement from 35.3% to 51.3%. We take that as a hint, no more.
- The study of agent runs shows how agents fail. It did not test this plugin.
- The rules cost time. For a small change, the plugin [asks for less](../guides/make-a-small-change.md).

## Where next

- [Build a feature](../guides/build-a-feature.md): the rules at work
- [Inside a plan run](../architecture/plan-run.md): one owner, and fresh agents
