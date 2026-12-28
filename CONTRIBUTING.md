# Contribute to beads-superpowers

Fork the repository, work from the `dev` branch, and open your pull request against `dev`.

## Which branch is which

| Branch | What it holds | Do you use it? |
|---|---|---|
| `dev` | Work for the next release | **Yes.** Start here, and send your pull request here |
| `main` | Releases only. It moves when a release ships | No. A pull request against `main` must change to `dev` |
| `dist` | The files that Claude Code installs. A script writes them from `main` | No. The next release overwrites any edit |

Your change goes to `dev`, then to `main` with the next release, and then to users through `dist`.

## Set up

```bash
git clone git@github.com:<your-user>/beads-superpowers.git
cd beads-superpowers
git switch dev
git switch -c fix/<what-you-fix>
```

You do not need `bd` or our task database. To try your change, start a session with `claude --plugin-dir .`.

## Make your change

Keep each pull request to one change. [AGENTS.md](AGENTS.md) has the rules for the code, and your coding agent reads it by itself.

| You change | Do this |
|---|---|
| A skill | Follow [Change a skill](AGENTS.md#change-a-skill). Keep the Iron Laws, the Red Flags and the tables of excuses |
| How a skill behaves | Add or update its test cases in `evals/<skill>/`, never inside `skills/` |
| The start hook | Read [the security rule](AGENTS.md#rules-that-always-hold) first. The hook must never run a file from the user's project |
| A file that the plugin needs, outside `skills/` | Add it to the list in `scripts/build-dist.sh`. Without that, no Claude Code user gets it |
| A version number | Do not. The maintainer sets it at the release |
| The pages in `docs/` | You can leave them. If your change makes a page wrong, say so in the pull request |

Then add one or two plain sentences to `CHANGELOG.md`, under `[Unreleased]`. Say what a user will notice.

## Run the checks

There is no CI, so run these yourself. You need bash, Python 3, jq and [just](https://github.com/casey/just).

```bash
just check                              # always
npx markdownlint-cli2 "**/*.md"         # if you changed Markdown
just selftest                           # if you changed a check
just agents                             # if you changed how an agent loads the plugin. Needs Docker
just shells                             # if you changed hooks/run-hook.cmd or run-hook-unix.sh. Needs Docker or Podman
```

A check says SKIP when a tool is missing. That is fine: say so in the pull request.

Evals start real agents and cost money, so you do not have to run them. If you did, [paste the result](AGENTS.md#run-the-evals). The maintainer runs them before a release.

## Open the pull request

The template asks for what a reviewer needs:

- What changes for a user, and why.
- Which agent wrote it, or that you wrote it by hand.
- That a person read the whole diff.
- What the checks said.

The maintainer reviews it, and merges it into `dev`. It reaches users with the next release.

## Ask or report

- Questions: [Discussions](https://github.com/DollarDill/beads-superpowers/discussions), or <dillon@algocents.com>.
- Security problems: follow [SECURITY.md](SECURITY.md). Never open a public issue for one.

Your contribution is licensed under [MIT](LICENSE).
