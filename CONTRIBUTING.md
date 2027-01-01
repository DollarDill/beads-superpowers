# Contribute to beads-superpowers

You do not need to be an expert, and a person helps you if you get stuck. There are three ways in:

- **A small fix,** such as a typo, a broken link or a clear bug: send it. You do not need to ask first.
- **Work that is ready to take:** pick one from the Ready column of [the board](https://github.com/DollarDill/beads-superpowers/projects), and write "I'll take this" on its issue. Is the column empty? [Say hello](https://github.com/DollarDill/beads-superpowers/discussions), and we find you something.
- **Something new,** such as a skill, or a skill that behaves differently: [share the idea](https://github.com/DollarDill/beads-superpowers/discussions/new?category=ideas) first. We shape it with you before you build it, so that your time counts.

## Send a change

1. Fork the repository on GitHub. Untick "Copy the `main` branch only", as you need `dev`. Then get your copy:

   ```bash
   git clone --branch dev https://github.com/<your-user>/beads-superpowers.git
   cd beads-superpowers
   git switch -c fix/<what-you-fix>
   ```

2. Make one change. Your coding agent reads the rules in [AGENTS.md](AGENTS.md) by itself.
3. If you changed a skill or a hook, and you have Claude Code, try it in a real session:

   ```bash
   claude --plugin-dir .
   ```

4. Say what a user will notice, in one or two plain sentences, in `CHANGELOG.md` under `[Unreleased]`. A typo needs no line.
5. Send it to your fork:

   ```bash
   git add <the files that you changed>
   git commit -m "<what changes for a user>"
   git push -u origin HEAD
   ```

6. Open a pull request against `dev`. The template asks for the rest.

## What happens next

1. GitHub runs the free checks. On your first change, we start them by hand.
2. A person reviews it, usually within a day. They merge it, ask for something, or say why not.
3. It reaches users with the next release, which names you.

## What we look for

| Your change | What it needs |
|---|---|
| Any | One thing at a time, and a person who has read all of it. Say if a coding agent wrote it |
| A skill | The rules in [Change a skill](AGENTS.md#change-a-skill) |
| How a skill behaves | Test cases in `evals/<skill>/`. Running them costs money, so we do that, not you |
| The start hook | [The security rules](AGENTS.md#rules-that-always-hold). It never runs a file from the user's project. GitHub does not run its tests, so run `scripts/run-hook-tests.sh` if you can |
| A new file outside `skills/` that the plugin needs | A line in the list in `scripts/build-dist.sh`. Without it, no Claude Code user gets the file |
| The version number | Leave it. We set it at the release |

## Run the checks yourself

You can leave this to GitHub. To see a fault sooner, you need bash 4 or newer, Python 3 and jq. The bash that comes with macOS is too old. In a container, run them as an ordinary user, as one test fails for root:

```bash
bash scripts/run-guards.sh
bash scripts/run-contracts.sh
```

A check says SKIP when a tool is missing, and that is fine. [AGENTS.md](AGENTS.md#run-the-checks) lists the slower ones.

## Which branch is which

| Branch | What it holds |
|---|---|
| `dev` | Work for the next release. Start here |
| `main` | Releases only |
| `dist` | The files that Claude Code installs. A script writes them |

- Stuck? [Get help](SUPPORT.md).
- How an idea becomes a release, and what the board means: [How we work](docs/how-we-work.md).
- Who decides, and how your role can grow: [GOVERNANCE.md](GOVERNANCE.md).
- Your contribution is licensed under [MIT](LICENSE).
