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


**beads-superpowers makes your coding agent work like a careful engineer: it agrees the design with you, tests first, proves its work, and remembers yesterday.** It works with Claude Code, Codex, OpenCode, and 9 more AI coding agents.

![You ask and approve through your coding agent. The agent loads skills from beads-superpowers, changes your project and tracks work in Beads](docs/assets/architecture/context.svg)

**New in 0.17.0:** a security fix, faster small changes, and an agent that can tell you why a session went wrong. [See what changes for you](docs/en/releases/v0-17-0.md).

## Install

On Claude Code, with [bd](https://github.com/gastownhall/beads) 1.4.0 or newer:

```bash
brew install beads
claude plugin marketplace add DollarDill/beads-superpowers
claude plugin install beads-superpowers@beads-superpowers-marketplace
cd your-project && bd init --skip-agents
```

[Every other agent, updates and removal](INSTALL.md)

## Try it

Start a new session, and ask for a change:

> Add a `--json` flag to the export command

The agent shows you a short design and waits for your yes. Then it writes a failing test, makes it pass, and shows you the proof. Next week, type `where are we`, and it picks up from there.

## What you get

| Without it | With it |
|---|---|
| Code before anyone agrees what to build | A design that you approve first |
| Tests at the end, or never | A failing test before the code |
| Guesses at a bug | The root cause, then the fix |
| "Done", with no proof | The command that proves it |
| A blank start in each session | Your tasks, decisions and lessons |

## Find your way

| I want to | Read |
|---|---|
| Do a task | [Guides](docs/en/guides/build-a-feature.md) |
| Know what each skill does | [Skills](docs/en/reference/skills.md) |
| See how it is built | [Architecture](docs/en/architecture/context.md) |
| Fix a problem | [Problems and fixes](docs/en/reference/problems-and-fixes.md) |
| Ask a question or share an idea | [Discussions](https://github.com/DollarDill/beads-superpowers/discussions) |
| Report a bug | [Issues](https://github.com/DollarDill/beads-superpowers/issues), or <dillon@algocents.com> |

The same docs are on [algocents.com](https://algocents.com/beads-superpowers/).

## Contribute

Pull requests go to the `dev` branch. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Thanks

- [Superpowers](https://github.com/obra/superpowers) by Jesse Vincent: the skills and the method
- [Beads](https://github.com/gastownhall/beads) by Steve Yegge: the task tracker and memory
- [gstack](https://github.com/garrytan/gstack/tree/main/document-release) by Garry Tan: `document-release`
- [skills](https://github.com/mattpocock/skills) by Matt Pocock: `stress-test` and `session-handoff`

[MIT license](LICENSE)
