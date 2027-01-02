# Known Deliberate Divergences

Each row is a decision to differ from superpowers on purpose. Do not undo one while you port a change. In each audit, test that its reason still holds.

## Safety: never weaken these

| Where | We do | Superpowers does | Why |
|---|---|---|---|
| Launcher and start hook | Refuse any program that sits inside the user's project. Clean `PATH` before each lookup | Looks up `bash` on `PATH` as it is | A project could plant its own `bash` or `bd` |
| Judgment and gate skills | Carry the Production-Grade Doctrine and its security line | No such rule | A shortcut or a dropped requirement is the user's choice, never the agent's |
| `subagent-driven-development`, `executing-plans`: rulings | The agent rules only where the spec settles it, and cites the place. A security finding is never ruled on or put aside. In a run without helpers, the third ruling stops the run | The agent rules on almost everything, and stops for four classes | Their list lets an agent put a security finding aside |
| The same two: severity | Severity stays. A security finding blocks the plan | Findings go into one list | A reason never makes a security fault smaller |
| `systematic-debugging`: signing example | Prints only a count of matches | Lists every signing identity | The list prints the secret's own value |
| `diagnosing-superpowers` | Cleans and audits every draft before it is shown. Issues go to our repository only. The search words come from a fixed list, and need a yes. The workspace is private to the user | Cleans drafts. Issues go to superpowers | The issue tracker is public. Some files are pinned by hash in `tests/skills/test-diagnosing-superpowers-contract.sh`: compare them with upstream in each audit |
| `test-driven-development`: `writing-good-tests.md` | Keeps three kinds of test that read source text: a named defect must not return, a security line must stay, and a labelled wording pin | Forbids all of them | Our product is text. These tests fail every time, and an eval is only a sample |
| Skills that ask before a destructive step | A skipped or automatic answer is not a yes | Plain wording | Some agents answer their own questions |

## Beads: the reason that this plugin exists

| Where | We do | Superpowers does | Why |
|---|---|---|---|
| All skills | Track work in `bd` | Todos, or a Markdown file | Work must outlive a session |
| `subagent-driven-development`, `executing-plans` | Beads is the record of progress. No `progress.md`, `task-start` or `task-done` | A progress file and two scripts | Two records drift apart |
| `using-git-worktrees`, `finishing-a-development-branch` | `bd worktree` always | The agent's own worktree tool first, then `git worktree` | `bd` shares the task database, and refuses to delete unsaved files, ignored ones too |
| `finishing-a-development-branch` | Ends with closing tasks, and pushing them after a yes | No end of session step | Unpushed tasks are lost to the next machine |
| Start hook, and the OpenCode, Hermes and Pi plugins | Add the user's tasks or memories to the first skill. Where the agent takes two texts, the memories come as a text of their own | The first skill only | Memory is the product |
| Beads itself | Call `bd` from skills and one hook. No beads plugin and no MCP server | Not used | One way to call it, with every command |
| Start hook: when it runs | Also on resume | Start, clear and compact | A resumed session needs its tasks |
| `test-driven-development` | Needs an approved plan or task before code | No such rule | It is the design gate of a default install |

## Method: our owner's choices

| Where | We do | Superpowers does | Why |
|---|---|---|---|
| `brainstorming`: approval | Nothing is built without a yes, whatever its size | A small, clear task or a one-file tool is built at once | The user decides what gets built |
| `brainstorming`: size | The text is theirs since 7.1.0, with one other size table: a small change, or a new tool in one file, gets a short design in chat and one task | A small change gets a short design file and a plan | The task holds the design |
| `brainstorming`, `writing-plans` | Offer a stress test when the spec or the plan is approved | Plain approval | The stress test is ours |
| `brainstorming`: builder check | Read-only, treats the spec as data, asks at most five questions | No limit | Too many questions tire the user |
| `subagent-driven-development`: fix rounds | A fresh helper for each round, with only the last report | The same helper for three rounds, then a fresh one | The author of a fault is its worst reader. Their claim that a helper can be resumed is true |
| `subagent-driven-development`: second review | Needs a green full suite too | The reviewer's word | A reviewer of a small diff cannot see damage elsewhere |
| `subagent-driven-development`: parallel work | Up to five tasks at once, each in its own worktree | One task at a time | Faster, and still separate |
| `writing-plans` | Says what a step in a text file must decide, and lists more empty phrases | Speaks of code only | Many plans here edit skills |
| `executing-plans` | Keeps its worked example in a reference file | Removed the example | The skill stays short after a compaction |
| Guardrail headings | `## Red Flags` | Some are `## Common Rationalizations` | `scripts/check-guardrail-floor.sh` counts the first |

## Shape and names

| Where | We do | Superpowers does | Why |
|---|---|---|---|
| All skills | No em dash, no emoji, shorter text | Both appear | The owner wants plain text. Port the meaning, not the characters |
| All skills | `beads-superpowers:<skill>` | `superpowers:<skill>` | The other name opens the other plugin |
| Scratch files | Under `.internal/` | Under `.superpowers/` | One ignored folder |
| Mockup server | Our name, no logo and no telemetry. Writes its state before it says that it is ready | Their brand. Says that it is ready first | Whoever waits for the signal reads the file at once |
| `using-superpowers` | Tool guides for each agent, with Copilot and OpenCode | Neutral words, with a guide for Muse | We support other agents |
| Muse | The hook starts through `/bin/sh` and our launcher. No marketplace file | Starts `bash` from `PATH`. Has a marketplace file | A project can put its own `bash` on `PATH`. Muse 1.5.5 does not read that file |
| Grok Build | A manifest with `"hooks": {}`, and a tool guide | Install steps only. An open pull request adds the same | Grok shows no hook output to its model |
| Qwen Code | `qwen-extension.json` | Install steps only | Qwen else loads the Gemini file, with the wrong tool names, and the first skill twice |
| OpenCode 2 | New text for each session, made in its own project. Made again after a compaction | One text for the whole service | Our text holds the memories of one project |
| Codex | `"hooks": {}`, and a marketplace file in `.codex-plugin/` | The same `hooks`, with no such file | Codex would load the Claude Code hook |
| `AGENTS.md` | `CLAUDE.md` is one line that imports it | No `CLAUDE.md` | Older Claude Code versions do not read `AGENTS.md` |
| `.github/` templates | Our own | Theirs | Ours send beads faults to beads |
| Tests for the Hermes plugin | Under `tests/hooks/`, with no new tool | `pytest` | The plugins differ, and our tests need no install |

## Not shipped

| What | Superpowers has | Why we do not |
|---|---|---|
| `writing-skills` | A skill for people who write skills | Too much to keep up. `AGENTS.md` holds our rules |
| Test scenarios inside `systematic-debugging` | Moved to its tests in 7.0.2 | They are not part of the skill |
| Chinese docs | Never had them | Removed in 0.17.0. Do not add them back |
