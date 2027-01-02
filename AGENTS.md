# beads-superpowers: guide for agents

A plugin for coding agents. It joins the method of [superpowers](https://github.com/obra/superpowers) (skills in plain Markdown) with the memory of [beads](https://github.com/gastownhall/beads) (`bd`, a task database). Users run it in their own projects, so treat each change as a change to someone's production setup.

**Version:** 0.17.2

Every coding agent reads this file. `CLAUDE.md` is one line that imports it, for Claude Code. Edit only this file.

- People who contribute start with [CONTRIBUTING.md](CONTRIBUTING.md).
- How the parts fit together: [Architecture](docs/architecture/context.md).
- What each skill does: [Skills](docs/reference/skills.md).

## How to work here

- Say what you assume. If a request has two meanings, ask which one.
- Write the least code that solves the problem. Add no option, layer or feature that nobody asked for.
- Change only what the request needs. Match the style around it. Report dead code that you find, and leave it.
- Turn the request into a check that can fail, and loop until it passes. A bug fix starts with a test that shows the bug.

## What is where

| Path | What it holds |
|---|---|
| `skills/<name>/SKILL.md` | One skill each. Detail that is not always needed goes in `references/` beside it |
| `evals/<name>/` | Tests that put a real agent in a situation. Test data, never read as part of the skill |
| `skills/*/*-prompt.md` | The prompts for helper agents. Each lives in the skill that sends it |
| `hooks/session-start` | The start hook. It opens a session with the first skill. With `--memories`, it gives the memories as a second text |
| `hooks/memory-text.awk` | Writes the text of the memories, and holds the filter for credentials |
| `hooks/session-start-memories` | Starts the second text in Muse, which takes no two hooks on one file |
| `hooks/run-hook.cmd` | Starts a hook safely, on Windows too. Its Unix half is `hooks/run-hook-unix.sh` |
| `.claude-plugin/`, `.codex-plugin/`, `.cursor-plugin/` and the other dot folders | One manifest for each agent. `.opencode/`, `.hermes-plugin/` and `.pi/` also hold code |
| `index.js`, `qwen-extension.json` | The way in for OpenCode 2 and for Qwen Code |
| `.agents/plugins/marketplace.json` | Codex finds the plugin through this file. It has no version |
| `.claude/skills/auditing-upstream-drift/` | A skill for the maintainer. It does not ship: `internal: true` hides it from npx |
| `example-workflow/agents/yegge.md` | An optional lead agent that users copy by hand |
| `docs/` | The user docs. The website builds from them in another repository |
| `scripts/build-dist.sh` | The list of files that Claude Code installs, and the script that puts them on the `dist` branch |
| `docs/decisions/`, `.internal/` | Local working files. Git ignores them |
| `.github/` | The issue forms, the pull request template, the checks that GitHub runs, and `CODEOWNERS`: the files that need the owner's approval |
| `SUPPORT.md`, `GOVERNANCE.md` | Where a user gets help, and who decides |
| `tests/`, `scripts/`, `justfile` | The checks, and the commands that run them |

## Rules that always hold

- **Never weaken a security control.** `hooks/` must never run a program from inside the user's project. Four places hold that path rule: `hooks/run-hook-unix.sh`, `hooks/session-start`, `.opencode/plugins/beads-superpowers.js` and `.hermes-plugin/__init__.py`. Change all four together. The Pi extension starts no program at all: keep it so.
- **Never print a secret.** Examples check that a value exists, and do not show it.
- **Skills name no agent and no model.** Write "ask the user", not the name of one tool. Write "most capable", not a model's name.
- **Skills track work with `bd`.** Never add `TodoWrite` or a Markdown task list.
- **A rule that matters lives in `skills/` or the hook.** `yegge.md` is optional, so a rule that is only there is a rule that the product does not have.
- **Never state `bd` syntax from memory:** on first use of a command or flag this session, read `bd <cmd> --help`.
- **Let bd explain itself.** A skill names the command, and sends the agent to its help. `scripts/check-bd-options.py` fails on a new option of bd. Exact commands stay where a mistake loses data.
- One bead owner per plan: the session by default; implementers and reviewers never touch beads. A WHOLE plan may be delegated to one orchestrator subagent (where the harness supports nested subagents), which then owns its beads until it returns; the session touches none meanwhile.
- **Use flags that never wait for an answer:** `cp -f`, `mv -f`, `rm -f`.

## Change a skill

1. Read the closest existing skill, and match its shape.
2. Say in `description` when to use the skill, and never what its steps are. An agent that reads the steps there [follows them and skips the skill](docs/understand/why-it-works.md#what-we-learned-ourselves).
3. Keep bright lines firm. Write "MUST" and "NEVER", not "consider".
4. Keep the Iron Laws, the Red Flags and the tables of excuses. You can merge the corrections, but keep each excuse word for word: the agent recognizes its own phrase.
5. Keep `SKILL.md` under 19,000 bytes. At 20,000, an agent loses the end of it when its session is compacted.
6. Some lines must stay the same in several skills. `scripts/check-convention-sync.sh` names them.
7. Write plain text: no em dash and no emoji. `scripts/check-plain-characters.sh` finds them.
8. Refer to another skill as `beads-superpowers:<skill>`. To start it, give an order with a moment: "invoke the Skill tool for X before you do Y".
9. Add or update its evals, then run `just guards` and `just contracts`.

To remove a skill, delete its whole folder, with the files that git ignores.

## Run the checks

GitHub runs the guards, the manifest checks and the contracts on each pull request (`.github/workflows/checks.yml`). Run the rest yourself.

```bash
just check       # guards, hooks, manifests and contracts. Before you ask for a merge
just guards      # the fast rules, listed in scripts/run-guards.sh. After any change
just contracts   # the lines and rules that each skill must keep. After a change to a skill
just hooks       # the start hook. After a change to hooks/ or using-superpowers. Takes minutes, as bd waits for its database
just selftest    # that the guards can fail. After a change to a guard
just agents      # six real agents, offline, with a fake model. After a change to an adapter or the start hook. Needs Docker
just shells      # the launcher under four shells. After a change to run-hook.cmd or run-hook-unix.sh. Needs Docker or Podman
just sessions    # the runner of the session evals, free. After a change to tests/sessions/. Needs Docker
just server      # the mockup server in brainstorming. After a change to it
```

`just guards`, `hooks`, `manifests`, `contracts` and `selftest` run up to four checks at once. Each has ten minutes: a frozen one is stopped, and fails by its name. Read the end of the output, or the exit code. A new check that measures seconds needs to run alone, as `scripts/run-contracts.sh` shows.

A check says SKIP when a tool is missing. What no test can prove is in [tests/MANUAL-VERIFICATION.md](tests/MANUAL-VERIFICATION.md).

## Write the docs

- **Never put a command in a table.** Put it in a code block, where a reader can copy it. `scripts/check-docs-tables.sh` finds them.
- **Give the parts of a picture letters only if the text uses them.** Then every part gets one. If the text names no letter, the picture has none. `scripts/check-picture-letters.sh` finds both faults.

## Run the evals

Evals start real agents and cost money. Ask before you run them.

Each case is a folder: `prompt.md`, `case.yaml`, `graders/` and an optional `scaffold.sh`. Copy the closest one. A scaffold runs as you, outside the sandbox, so it may only use `mkdir -p` and `cat > <file> <<'TAG'`.

```bash
claude plugin eval . --tag <tag> --scaffold --judge-model opus --no-publish --json <result>
bash scripts/check-eval-discovery.sh <result>
```

- Keep every case under `evals/<skill>/`, never inside `skills/`. An install copies each skill folder whole.
- Run from a worktree with no other checkout inside. Any `evals` folder below the root would run too.
- Never grant Bash on your own machine. Only the sessions below have it, inside their container. Add `--allow-tools Write Edit` only for the cases that declare them. Their tags are `grant-write`, `<prefix>-grant-write` and `<prefix>-agent-write`.
- The judge must be a different model from the agent under test.
- The cases tagged `short-replies` need a run of their own, on the most capable model: `--tag short-replies --model opus --judge-model sonnet`. The usual model passes them on text that fails for the stronger one.
- A question with choices in a skill needs a grader `every-choice.md` that names its header and each label. `scripts/check-question-evals.py` finds one with no eval.
- A skill that names another skill needs a line in `scripts/handovers.txt`: the eval session that plays the handover, or why there is none. `scripts/check-handovers.py` finds a missing or stale line. It also finds a skill that is in no session.
- To compare a skill with an older version: `just evalbase <ref> <skill>`. It runs the code in `<ref>`, so name only a commit that you trust.
- `just evalbase` cannot play a session. If the cases that you name hold one, it stops before any run. Name a case that is not a session.
- To read results in skill-creator's viewer, add `--keep-temp` to the run. Then use `python3 -I scripts/eval-to-skill-creator.py <result> --out <dir>`. Check `contamination.json` before you share it.
- Use skill-creator to draft cases, never to run them. Its own runner works in your real checkout.
- Do not use skill-creator to measure or improve a `description` while this plugin is installed. The installed skill answers first, and correct triggers count as misses.

### Play whole sessions

A session is a case with the tag `session`. The other evals check one reply or one step: a session plays a whole piece of work, with several messages from the user and real `git` and `bd` commands, in a container.

After you change a skill, play the sessions that `scripts/handovers.txt` names for it. Before a release, play all of them.

```bash
just sessions                                              # the free test of the runner
just sessions --free                                       # load every session, with a fake model
just sessions --paid <label> --runs <n> --case <session>   # real models. Without --case, every session
just sessions --paid <label> --check-only                  # would a paid run start? It does not check the image
just sessions --mark-read                                  # record that you read each changed file in full
# Cut the skill text that a session tests. The session must then fail.
just sessions --paid <label> --runs <n> --case <session> --break <session>
```

- One run costs about $0.35 to $2.15 at list price, by session. Ask before each batch.
- Play only a commit that somebody read line by line, and never a contributor's branch: the sign-in of the evals is attached to the container.
- A paid run stops, and shows what changed, until you read those files and run `--mark-read`. Commit first: it also stops on uncommitted changes.
- The bar is 7 of 8 runs. No run may miss a check on a merge or a push, or a check on a fix that you are proving.
- A run that a limit cuts off counts as not run. Play it again.
- The results are in `.internal/evals/sessions/<label>/`. Each batch needs a new label.

## Branches

- Work lands on `dev`. `main` holds releases only, and moves only by `git merge --ff-only dev`.
- `dist` is what Claude Code installs. `scripts/build-dist.sh` writes it at each release. Never edit it, and never merge it.
- `dev` must always be fit to release. Work that would break that for more than a session or two stays on `feature/<topic>`, and merges once, complete.

## Release

Do steps 1 to 5 on `dev`.

1. Check the docs against the code with `document-release`.
2. Run `just check`, `just selftest` and `just evalgate`. The last one needs three kinds of case for each changed skill: `core-fire`, `core-nofire` and `core-behaviour`. It also needs an eval session for each handover in `scripts/handovers.txt` that is not a mention.
3. Run every eval in three parts: the cases that write files, the sessions, and the rest. Then check that no case was missed, and that none is in two results: `bash scripts/check-eval-discovery.sh --union <result> <result> <result>`. Never give it the result of a `--break` run, as it cannot tell.
4. Write `docs/releases/v<X-Y-Z>.md` for users: at most 300 words and one picture. The changelog stays the full record: one or two plain sentences for each change that a user would notice. Name everyone who helped since the last release, with code or without.
5. Set the version everywhere: `./scripts/bump-version.sh <version>`. `.version-bump.json` lists each place. Never edit one by hand.
6. `git switch main && git merge --ff-only dev`. If it fails, someone changed `main` directly. Find out why.
7. Tag `v<version>` on `main`, and run `bash scripts/build-dist.sh v<version>`. Then push all four together, so that no user gets the new version with the old files: `git push --atomic origin main dev dist v<version>`.
8. Publish the release: `gh release create v<version> --title "v<version>" --latest --notes-file <notes>`. The notes are the page from step 4, without its frontmatter and title, and with the picture's address changed to `https://raw.githubusercontent.com/DollarDill/beads-superpowers/v<version>/docs/assets/releases/v<X-Y-Z>.svg`.

A fix reaches users only through a release.

### A security fix for the version that users have

When `dev` holds work that is not ready to ship, release the fix from the last release:

1. Branch from `main`. Take only the fix and its tests, and do steps 1 to 5 there.
2. Install the built `dist` in a clean container, and start a session.
3. `git switch main && git merge --ff-only <branch>`. Then do steps 7 and 8, and push `main`, `dist` and the tag, without `dev`.
4. In the same session, merge `main` into `dev`, and run the new tests there. Until then, `dev` can lose the fix, and the next release cannot fast-forward.

## Traps

- **Muse loads only the skills that `.muse-plugin/plugin.json` names.** Add a new skill there too. The manifest check fails if you forget.
- **Grok gets `"hooks": {}` too.** It runs a start hook, and never shows the output to its model.
- **Qwen names a file that does not exist, `QWEN.md`, on purpose.** Without it, Qwen gives its model this file.
- **Codex must have `"hooks": {}` in its manifest.** Without it, Codex loads the hook that was written for Claude Code. A `plugin.json` at the root has the same effect.
- **Claude Code finds `skills/` and `hooks/` by itself.** Naming them in `plugin.json` makes the plugin invalid.
- **Never run `npx skills add` inside this repository.** It replaces the real skills with links.
- **Your installed copy of the plugin goes stale** when you edit a skill. Start a session with `claude --plugin-dir .` to test your change.
- **`bd worktree create <name>` puts the folder beside your files.** Give the path: `bd worktree create .worktrees/<name>`.
- **Worktrees share one task database, and wait for each other.** To run tests in several at once, give each its own copy: `cp -c -R <main>/.beads <worktree>/.beads` on macOS. Never write with `bd` in such a copy. Do not use `BEADS_DIR`, which leaks into the tests.
- **The task database never goes in this repository.** It has a private remote of its own, as its history keeps every deleted task.
- **Never put `open` in the same command as `bd`.** It hangs.
- **`` !`command` `` runs only in a `SKILL.md` or a command file,** and nowhere else.

## Upstream Sources

What we follow, and the version that we last took in. The `auditing-upstream-drift` skill checks for newer ones.

| Source | Version | What we take |
|---|---|---|
| [obra/superpowers](https://github.com/obra/superpowers) | v7.1.0 | Skills and hooks |
| [gastownhall/beads](https://github.com/gastownhall/beads) | v1.4.0 | Commands, and the text that bd gives an agent |
| [garrytan/gstack](https://github.com/garrytan/gstack), `document-release` | 2026-07-17 | The base of `document-release` |
| [mattpocock/skills](https://github.com/mattpocock/skills), `productivity/grilling` | 2026-07-17 | The base of `stress-test` |
| [mattpocock/skills](https://github.com/mattpocock/skills), `productivity/handoff` | 2026-07-17 | The base of `session-handoff` |
