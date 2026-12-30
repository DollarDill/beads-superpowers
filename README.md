<p align="center">
  <img src="assets/banner.svg" alt="beads-superpowers - Process discipline and persistent memory for AI coding agents" width="100%" />
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
  <a href="https://github.com/DollarDill/beads-superpowers/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/DollarDill/beads-superpowers?color=4f46e5"></a>
  <a href="https://github.com/DollarDill/beads-superpowers/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/DollarDill/beads-superpowers?style=social"></a>
  <a href="CONTRIBUTING.md"><img alt="PRs welcome" src="https://img.shields.io/badge/PRs-welcome-brightgreen.svg"></a>
  <a href="https://algocents.com/beads-superpowers/"><img alt="Docs" src="https://img.shields.io/badge/docs-algocents.com-0ea5e9.svg"></a>
</p>

**beads-superpowers makes your coding agent work like a careful engineer: it agrees the design with you, tests first, proves its work, and remembers yesterday.** It works with Claude Code, Codex, OpenCode, and 12 more AI coding agents.

![You ask and approve through your coding agent. The agent loads skills from beads-superpowers, changes your project and tracks work in Beads](docs/assets/overview.svg)

## Install

1. Install [bd](https://github.com/gastownhall/beads) 1.4.0 or newer, the task tracker behind the memory:

   ```bash
   brew install beads
   ```

2. Add the plugin to your agent:

   Claude Code:

   ```bash
   claude plugin marketplace add DollarDill/beads-superpowers
   claude plugin install beads-superpowers@beads-superpowers-marketplace
   ```

   Codex:

   ```bash
   codex plugin marketplace add DollarDill/beads-superpowers
   codex plugin install beads-superpowers@beads-superpowers-marketplace
   ```

   [Every other agent](INSTALL.md#2-add-the-plugin) has its own command.

3. Set up each project:

   ```bash
   cd your-project
   bd init --skip-agents
   ```

### Supported agents

Every agent gets all the skills. They differ in how your tasks and lessons reach a new session.

| Agent | Your memories in a new session | We run full tests on it |
|---|---|---|
| Claude Code | Loaded for you | Yes |
| OpenCode 1 and 2 | Loaded for you, except on Windows | Yes |
| Codex | The agent loads them itself | Yes |
| Cursor | Loaded for you | No |
| GitHub Copilot CLI | Loaded for you, from version 1.0.11 | No |
| Hermes Agent | Loaded for you, except on Windows | No |
| Muse | Loaded for you, after you approve the hook | Start of a session only |
| Qwen Code | Loaded for you | Start of a session only |
| Grok Build | The agent loads them itself | Start of a session only |
| Factory Droid | Uses the Claude Code setup. Not confirmed | No |
| Devin CLI | The agent loads them itself | No |
| Gemini CLI | The agent loads them itself | No |
| Kimi Code | The agent loads them itself | No |
| Pi | The agent loads them itself, if they are not there yet | No |
| Antigravity | The agent loads them itself | No |

"Start of a session only" means that we installed it in the real agent and checked what its model is given, on Linux. Nobody has run a full session on it with us yet.

[Install commands for every agent, updates, removal and quick fixes](INSTALL.md)

## Try it

Start each session with `getting-up-to-speed`. On Claude Code, that is:

```text
/beads-superpowers:getting-up-to-speed
```

The agent reports where the project stands, then waits. Ask for a change:

> Add a `--json` flag to the export command

It shows you a short design and waits for your yes. Then it writes a failing test, makes it pass, and shows you the proof. [The steps, one by one](docs/guides/make-a-small-change.md)

## What you get

| Without it | With it |
|---|---|
| Code before anyone agrees what to build | A design that you approve first |
| Tests at the end, or never | A failing test before the code |
| Guesses at a bug | The root cause, then the fix |
| "Done", with no proof | The command that proves it |
| A blank start in each session | Your tasks, decisions and lessons |

## How a piece of work flows

You start with `getting-up-to-speed`, then ask for a change. From there, the agent moves from skill to skill, and stops where it needs you.

![You start a session and run getting-up-to-speed, then ask for a change. The agent agrees the design with you, stress-tests it if you want, and plans the work. It builds, reviews, proves the result, updates the docs and finishes. A small change goes from the agreed design straight to a tested build, then to the proof](docs/assets/skill-flow.svg)

For larger work, the agent stops for you at five points. [Build a feature](docs/guides/build-a-feature.md) walks through them.

### When something goes wrong

![A failing test or a bug starts systematic-debugging, which finds the cause and then the fix. A bad session leads to diagnosing-superpowers and a report with proof. A review comment starts receiving-code-review, which gives a fix or a reason not to. A failing task database starts project-init, which repairs it](docs/assets/skills-trouble.svg)

### When the work grows

![A question starts research-driven-development and leaves findings that are kept. Separate problems start dispatching-parallel-agents. Work that needs its own space starts using-git-worktrees. You run bd-worktree for a second session on the same task list](docs/assets/skills-scale.svg)

### Between sessions

![You run session-handoff, and the next session picks up from it. When there are too many lessons to list, memory-curator offers to merge them and to name them well](docs/assets/skills-memory.svg)

## The skills

<!-- Every distributed skill appears here except using-superpowers, which opens each session. -->

| When you | Skill | What the agent does |
|---|---|---|
| **Design** | `brainstorming` | Agrees the design with you before any code |
| | `stress-test` | Challenges the design or plan, point by point |
| | `research-driven-development` | Researches a question, and saves what it finds |
| **Plan and build** | `writing-plans` | Splits the work into small tasks, each with a check |
| | `subagent-driven-development` | Gives each task to a fresh agent, then reviews it |
| | `executing-plans` | Runs the whole plan in one session |
| | `test-driven-development` | Writes a failing test, then the code |
| | `dispatching-parallel-agents` | Runs separate tasks at the same time |
| | `using-git-worktrees` | Keeps the work on its own branch and folder |
| **Fix** | `systematic-debugging` | Finds the root cause before the fix |
| | `diagnosing-superpowers` | Explains why a session went wrong |
| **Check and finish** | `requesting-code-review` | Has a fresh agent review the change |
| | `receiving-code-review` | Checks review comments before acting on them |
| | `verification-before-completion` | Proves that it works before it says "done" |
| | `document-release` | Brings the docs in line with the change |
| | `finishing-a-development-branch` | Merges or opens a pull request, then cleans up |
| **Remember** | `memory-curator` | Tidies the stored lessons |
| | `project-init` | Sets up or repairs the task database |
| **Start yourself** | `getting-up-to-speed` | Reports where the project stands. Run it first in each session |
| | `session-handoff` | Writes a handoff for the next session |
| | `bd-worktree` | Opens a second workspace for another session |

[What starts each skill, in detail](docs/reference/skills.md)

## Find your way

| I want to | Read |
|---|---|
| Change something small | [Make a small change](docs/guides/make-a-small-change.md) |
| Build something new | [Build a feature](docs/guides/build-a-feature.md) |
| Know why a session went badly | [Find what went wrong](docs/guides/find-what-went-wrong.md) |
| Move to a newer bd | [Upgrade the task database](docs/guides/upgrade.md) |
| See my tasks on every machine | [Share one database](docs/guides/share-one-database.md) |
| Remove the old `curl` install | [Leave the old installer](docs/guides/leave-the-old-installer.md) |
| Know what it remembers | [How the memory works](docs/understand/memory.md) |
| Know why it has these rules | [Why it works](docs/understand/why-it-works.md) |
| See how it is built | [Architecture](docs/architecture/context.md) |
| Change how it behaves | [Settings](docs/reference/settings.md) |
| Fix a problem | [Problems and fixes](docs/reference/problems-and-fixes.md) |
| Ask a question or share an idea | [Discussions](https://github.com/DollarDill/beads-superpowers/discussions) |
| Report a bug | [Issues](https://github.com/DollarDill/beads-superpowers/issues), or <dillon@algocents.com> |

[algocents.com](https://algocents.com/beads-superpowers/) has the docs too, and can be a release behind.

## Contribute

Pull requests go to the `dev` branch. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Thanks

- [Superpowers](https://github.com/obra/superpowers) by Jesse Vincent: the skills and the method
- [Beads](https://github.com/gastownhall/beads) by Steve Yegge: the task tracker and memory
- [gstack](https://github.com/garrytan/gstack/tree/main/document-release) by Garry Tan: `document-release`
- [skills](https://github.com/mattpocock/skills) by Matt Pocock: `stress-test` and `session-handoff`

[MIT license](LICENSE)
