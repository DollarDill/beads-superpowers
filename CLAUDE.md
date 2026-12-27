<!-- Based on https://github.com/forrestchang/andrej-karpathy-skills (MIT License) -->

# beads-superpowers — Agent Instructions

Behavioral guidelines to reduce common LLM coding mistakes, plus project-specific instructions.

> **Canonical agent-instruction file for all harnesses.** `AGENTS.md` is a symlink to this file. Sections that name a specific harness (e.g. the Claude Code plugin cache, DCI in `SKILL.md`) apply only to that harness — other agents can skip them. **Windows note:** `AGENTS.md` is a git symlink; on Windows enable `git config core.symlinks true` (or Developer Mode) before cloning, or it checks out as a text file containing the path.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:

- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:

- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:

- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:

- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:

```text
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

---

**These guidelines are working if:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, and clarifying questions come before implementation rather than after mistakes.

---

## Project Overview

A plugin for Claude Code, Codex, and OpenCode (verified; Codex: skills, no SessionStart hook by design) plus 9 best-effort harnesses — Cursor, Gemini CLI, GitHub Copilot CLI, Kimi Code, Antigravity, Factory Droid, Pi, Devin CLI, and Hermes Agent — that merges [Superpowers](https://github.com/obra/superpowers) skills (v7.0.1) with [Beads](https://github.com/gastownhall/beads) issue tracking (v1.4.0). It gives AI coding agents composable process-discipline skills (TDD, brainstorming, systematic debugging, code review, verification) plus persistent task memory via a Dolt-backed database.

**Repository:** <https://github.com/DollarDill/beads-superpowers>
**Version:** 0.17.0
**License:** MIT (fork of obra/superpowers, also MIT)

## Architecture

- `.claude-plugin/` — Claude Code plugin manifest (`plugin.json`) and marketplace config (`marketplace.json`). Auto-discovered by Claude Code.
- `.codex-plugin/` — Codex CLI plugin manifest (`plugin.json`) and marketplace config (`marketplace.json`). Mirrors `.claude-plugin/` for Codex compatibility. The repo-root `.agents/plugins/marketplace.json` (version-less) is the Codex marketplace source manifest — without it, Codex marketplace sources find zero installable plugins.
- `skills/` — one skill per `skills/<name>/SKILL.md` directory. Some include prompt templates (`implementer-prompt.md`, `researcher-prompt.md`), `references/` files (step detail loaded on demand, keeping `SKILL.md` under the size cap) or helper scripts. Auto-discovered by Claude Code — do NOT declare in `plugin.json`.
- `agents/` — Removed in v0.6.0. Code-reviewer is now dispatched via `skills/requesting-code-review/code-reviewer.md` prompt template. Subagents (implementer, researcher) use prompt templates inside their skills, not standalone agent files.
- `hooks/` — `session-start` (SessionStart: injects `using-superpowers` + composed beads context — curated memories + a `bd prime` pointer), the single recurring hook. Multi-format output supports Claude Code, Cursor, Copilot CLI and generic CLIs. Registered in `hooks/hooks.json` (Claude Code) and `hooks/hooks-cursor.json` (Cursor). Auto-discovered. Codex runs no hook by design (see Common Gotchas).
- `.opencode/` — OpenCode plugin (`plugins/beads-superpowers.js`, upstream-parity base + beads graft) + `INSTALL.md`. Git-install only via the opencode.json plugin spec; copies made by pre-0.12 releases are removed by hand (`.opencode/INSTALL.md`).
- `.hermes-plugin/` — Hermes Agent plugin: `plugin.yaml` (the only **YAML** manifest — registered in `.version-bump.json`'s `prose[]`, not `files[]`, which is jq-only) + `__init__.py` (upstream-parity base + beads graft). The only best-effort harness with a **runtime component**: its `pre_llm_call` hook execs `hooks/session-start --emit-plain` (through the `hooks/run-hook.cmd` launcher; on native Windows it starts no child and injects a static fallback pointer) and injects the result, the same delta the OpenCode plugin carries in JS. All selection/degradation policy stays in the composer — never reimplemented here. Anti-fork guard: `tests/hooks/test-hermes-injection.sh`.
- `example-workflow/` — Ready-to-use project template: `agents/yegge.md` (lean router — triages requests and routes to skills). `yegge.md` is copied manually into `~/.claude/agents/` (opt-in; not installed by default).
- `docs/` — Docs content only: `docs/en/` (English pages) + shared `docs/assets/`. Source of truth for the site's prose. The site itself is built and published from the private the-factory-website repo (`tenants/beads-superpowers/`), not from this repo (ADR-0050).
- `docs/decisions/` — Architecture Decision Records (ADRs). Local working docs (gitignored).
- `.internal/` — Working docs (gitignored): specs from brainstorming, plans from writing-plans, research output, audits, reference docs, `.internal/sdd/` (SDD scratch), and `.internal/brainstorm/` (brainstorm server sessions).
- `tests/` — deterministic suites (hooks, manifests, skills contracts, docs snippet contracts, launcher containment under several shells, brainstorm-server Node tests) run via the `just` surface. Checks no suite can prove (auth-gated or interactive) are listed in `tests/MANUAL-VERIFICATION.md`. (The 4 LLM-driven suites were removed in the 2026-07 fat audit — successor: the per-skill `evals/` cases below.)
- `skills/<skill>/evals/` — skill behaviour evals beside their skill: one directory per case, `skills/<skill>/evals/<case>/` (`prompt.md`, `case.yaml`, `graders/`, `scaffold.sh`), run with `claude plugin eval` (see Build & Test). Root `evals/` holds only `results/` (gitignored). `just evalgate` (release-time) requires core-fire, core-nofire and core-behaviour cases for every skill changed since `origin/main` (override the base with `EVAL_GATE_BASE`); a change confined to `skills/<x>/evals/` does not gate skill x.
- `scripts/` — `bump-version.sh` (sync version across all surfaces declared in `.version-bump.json` — JSON manifests + prose), `check-skill-count.sh` (guard: forbid hardcoded skill counts + structural self-consistency), `check-agent-bead-stamp.sh`, `check-convention-sync.sh` (verify shared convention blocks are byte-identical across skills), `lint-shell.sh` (shellcheck gate over tracked `.sh` with committed baseline; visible SKIP when shellcheck absent), `check-askuser-genericization.sh` (guard: skills use generic question-tool phrasing — ADR-0041), `check-model-genericization.sh` (guard: no hardcoded Claude model names in harness-neutral content — capability tiers only), `check-guardrail-floor.sh` (guard: ADR-0049's "never remove to zero" made mechanical — counts guardrail lines per skill against the committed `guardrail-floor-baseline.txt` and fails on a drop to zero or an unjustified decrease; a recorded `0` is a legitimate, disclosed zero for capability skills with no bright lines), `check-doctrine-floor.sh` (guard: the skills that implement keep their own Production-Grade Doctrine floor), `check-secret-echo.sh` (guard: no example in `skills/` or `hooks/` prints a secret's value — presence-only idioms), `check-skill-size.sh` (guard: no `SKILL.md` at or over 20,000 bytes, the compaction re-attach cut — committed `skill-size-baseline.txt` ratchet, WARN at 19,000), `check-eval-scaffolds.sh` (guard: an eval `scaffold.sh` may only write fixture files — it runs as the user, outside the eval sandbox), `check-eval-gate.sh` (the `just evalgate` release gate — not part of `just check`), `check-eval-discovery.sh` (checks a `claude plugin eval --json` result found exactly the tracked cases, or at least one on a filtered run; no result file is a failure; `--union` checks the results of a suite split across runs together), `eval-to-skill-creator.py` (run with `python3 -I`: converts a plugin eval result into skill-creator's workspace layout for its viewer, plus a `contamination.json` trace scan), `eval-baseline.sh` (`just evalbase`: one skill's cases against a `<ref>` snapshot and the working tree, per-case pass-rate table). `run-guards.sh`, `run-hook-tests.sh` and `run-contracts.sh` are the `just` entrypoints; `run-guards.sh` holds the full guard list.

## Key Design Decisions

- **Skills are pure Markdown** — No executable code in skills. Claude Code auto-discovers `skills/*/SKILL.md`. Platform-agnostic by design. `skills/<skill>/evals/` holds eval fixtures, `scaffold.sh` included: test data, not skill content, never loaded as skill instructions; scaffolds run only under `claude plugin eval --scaffold`, gated by `check-eval-scaffolds.sh`. (Helper scripts such as `project-init/scripts/diagnose.sh` already sit under `skills/`.) (See: upstream superpowers architecture)
- **Prompt templates over standalone agent files** — Subagent prompts (`implementer-prompt.md`, `researcher-prompt.md`) live inside their skills. Only the orchestrator (`yegge.md`) is a standalone agent file. Prevents drift between skill and dispatch instructions. (See: ADR-0003)
- **`bd` replaces TodoWrite everywhere** — Every `TodoWrite` reference in upstream superpowers replaced with `bd` commands. Beads provides persistent cross-session memory that TodoWrite lacks.
- **Three-layer architecture for example workflow** — `CLAUDE.md` (behavioral principles + project context) + `agents/yegge.md` (orchestration — triage + skill routing) + prompt templates (subagent dispatch). Each layer has a distinct responsibility. (See: ADR-0003, ADR-0032)
- **`yegge.md` is opt-in and never load-bearing** — it is copied manually (Claude Code only, absent from a default install). It MUST NOT be counted when reasoning about, auditing, or claiming whole-product behaviour, and MUST NOT be cited as evidence that the product enforces something. Any behaviour that matters has to hold on a default install — the session-start hook plus `skills/` — where `yegge.md` may reinforce a rule but never supply it. **If a rule exists only in `yegge.md`, the product does not have that rule.** Same test for any other opt-in surface.
- **MkDocs Material for docs site** — HashiCorp/Terraform-style sidebar, dark theme, Mermaid diagrams. Template variables via macros plugin avoid hardcoded counts; the config and macros now live in the-factory-website repo, not here. (See: ADR-0001, ADR-0050)
- **Per-task worktree isolation for parallel SDD** — Independent plan tasks execute in parallel (max 5), each in its own `bd worktree`. Prevents merge conflicts between concurrent subagents. (See: ADR-0002)
- **Dev-branch integration model** — All work lands on `dev`; `main` is released-only and advances exclusively via `git merge --ff-only dev` at release cut (hotfixes ride dev as patch releases — drift is self-detecting). `main` carries force-push/deletion protection (`gh-pages` did too until its 2026-07-22 retirement). (See: ADR-0060)
- **Multi-release epics develop on a long-lived `feature/<topic>` branch, not on `dev`** — they merge to `dev` **once**, complete. `dev` must stay releasable (the release cut is `--ff-only dev`) and safe to branch from, since it is also the contributor PR target; a half-finished epic on `dev` breaks both. Test: would `dev` be un-releasable for more than a session or two if this landed incrementally? Ordinary multi-session work still lands on `dev`. (See: ADR-0066, amending ADR-0060 item 1)

## Common Gotchas

- **Embedded Dolt mode** — `.beads/metadata.json` `dolt_mode: embedded` runs the Dolt engine **in-process** (no separate sql-server). This does NOT disable sync: `bd dolt status/show/push/pull` all work. The remote is the dedicated private repo `DollarDill/beads-superpowers-beads` (slug only — content is auth-gated), decoupled from this public code repo (ADR-0057); the code repo itself carries **zero** dolt refs — any reappearing is a regression (`bash skills/project-init/scripts/diagnose.sh` flags it). New-machine bootstrap: clone this repo, then `bd init --non-interactive --skip-agents --prefix beads-superpowers --remote "git+ssh://git@github.com/DollarDill/beads-superpowers-beads.git"` — hydrates the full DB from the private remote. Genuine push failures are setup-specific (diverged history, GitHub push-protection if a token is in Dolt history) — see the `project-init` skill, not a blanket "embedded fails".
- **Parallel worktrees contend on the embedded beads DB** — embedded mode means every `bd` process takes the same file gate lock (`.beads/embeddeddolt.gate.lock`); Dolt's concurrency needs server mode. Worktrees find the main checkout's `.beads`, so suites run in several worktrees at once queue behind each other (`just hooks` runs `bd recall` per memory). Fix: give each worktree its own APFS copy-on-write clone, `cp -c -R <main>/.beads <worktree>/.beads` (bd uses the nearest `.beads`; it is gitignored). Do NOT use `BEADS_DIR` — it leaks into tests that `bd init` their own scratch DB (`test-kb-retrieval-contract.sh`). A clone is a test snapshot: never run `bd` writes inside a worktree; write from the main checkout.
- **bd v1.2.0 and v1.2.1 are POISONED — never install them** — both were published by accident on 2026-08-11 without release testing, and `go.mod` retracts them (along with v1.1.1). Running either binary **once** migrates the local Dolt schema **v53 → v65**, after which every other bd binary refuses to start: `schema version mismatch: database is at v65, binary knows up to v53`. Recovery is ~2 minutes — [upstream runbook](https://beads.gascity.com/recovery/accidental-1-2-1-release): roll the schema cursor back to v53 with one `dolt sql` command, or use `BD_IGNORE_SCHEMA_SKEW=1 bd <command>` as a stopgap (verified on 1.3.x; unverified under 1.4.0). **Upgrade every machine and clone to v1.4.0 BEFORE recovering**, or a leftover 1.2.1 binary silently re-migrates the database. **Minimum supported bd is v1.4.0**, for its security fixes (a committed `.beads/.env` could copy shell secrets into synced settings, and committed shared config or a replicated config row could redirect AI, tracker or Dolt credentials to another endpoint; beads CHANGELOG [1.4.0-rc.1] Security). Every earlier release, v1.3.x included, is unsupported (v1.3.4 was the minimum through plugin 0.16.0). bd v1.4.0 refuses every command on a pre-v74 store, reads and `bd export` included, until `bd migrate schema` runs; the migration is one-way and going back means restoring a backup, so it is the user's decision and the user types the command (project-init's Version floor section and `references/upgrading-bd.md` have the steps; the session-start hook prints a notice when it meets the refusal). Back up first with the bd you have now, before installing 1.4.0, `install -d -m 700 ~/.beads-recovery && if [ -e ~/.beads-recovery/pre-upgrade.jsonl ]; then mv -f ~/.beads-recovery/pre-upgrade.jsonl ~/.beads-recovery/pre-upgrade-$(date +%Y%m%d-%H%M%S)-$$.jsonl; fi && bd export --all -o ~/.beads-recovery/pre-upgrade.jsonl` (plain `bd export` drops memories; once 1.4.0 is installed, `bd export` refuses an unmigrated store, so the fallback is a raw copy of `.beads/` while nothing writes to it), and finish `bd dolt push/pull` before installing: remote-backed stores keep the designated-migrator gate and push/pull are refused until migrated. After migrating, run `bd recompute-blocked` once per workspace (idempotent): in embedded mode a stale `is_blocked` flag can silently hide ready beads from `bd ready` (beads CHANGELOG [1.3.2] upgrade notes).
- **Zero-remote `bd dolt push` adoption: fails closed on v1.3.0+, silently adopts on v1.1.0 – v1.2.2** — on v1.3.0+ (upstream #5068, verified 2026-09-16 against the v1.3.0 binary, rechecked against v1.4.0 `bd dolt push --help`) adoption prompts (defaulting to no) and **fails closed non-interactively**, which is every agent shell; `--yes` consents ahead of time, and `--no-adopt` / `BD_NO_REMOTE_ADOPT=1` disables adoption entirely and wins over `--yes`. On v1.1.0–v1.2.2 (v1.2.2 is the v1.1.2 tree under a higher number), with NO Dolt remote configured, `bd dolt push` does not error; it silently pushes the beads DB to the git origin instead (a real, reproduced ADR-0057 incident). Whatever the version, always chain remote swaps in one command — `bd dolt remote remove origin && bd dolt remote add origin <url>` — never leave the remote empty between the two.
- **Remote swaps: collision guard + stale `sync.remote`** — on v1.3.0+ a git-origin collision guard makes `bd dolt remote add` refuse a URL matching git origin unless `--allow-git-origin` is passed (upstream PR #4153; verified 2026-09-16 against the v1.3.0 binary via `bd dolt remote add --help`). It is not present on v1.1.2 or v1.2.2. For a deliberate same-repo setup, pass the flag rather than fighting it. Separately, `bd dolt remote remove` can still leave `sync.remote` stale or commented out in `.beads/config.yaml`. On v1.4.0, `bd config set sync.remote <url>` updates an existing flat dotted key in place instead of nesting it (beads CHANGELOG [1.4.0-rc.1] Config, reversing v1.3.1's nested write, which exited 1 when `sync:` already held a scalar). Verify `sync.remote` after any swap, and if the key is absent or malformed, edit `.beads/config.yaml` by hand.
- **Reference-class knowledge lives in beads, not `bd memories`** — the `memory-curator` taxonomy makes `@type` the routing decision: `research`/`design`/`decision` notes (pointers to docs/ADRs) become **deferred knowledge-beads** (`status=deferred`, far-future `defer_until`, GC-safe, hidden from `bd ready`) tagged with the `kb` label + 1–3 topic labels, while `lesson`/`pattern`/`root-cause`/`correction` stay injected memories. Retrieve by topic with `bd list --label <topic> --status all` or by keyword with `bd search "<keyword>" --status all` (titles only — body terms need `--desc-contains "<term>"`); read hit bodies with multi-id `bd show` or `bd list … --flat --long -n 10` before relying on them; retire stale entries with `bd supersede <old> --with <new>`. `bd memories <keyword>` only covers injected memories. Keep the far-future `--defer` date (2099-01-01) on kb beads: bd v1.3.0+ auto-wakes any dated defer whose date has passed on `bd ready` (beads CHANGELOG [1.2.1] entry, shipped in v1.3.0), so a near date would surface them in the work queue.
- **`agent.profile` conflicts with Land the Plane by default** — `bd prime` words git/commit authority per `agent.profile` / `BD_AGENT_PROFILE` (default `conservative`, per `bd prime --help`), which tells agents not to commit or push without explicit authority — contradicting Land the Plane when no `.beads/PRIME.md` override is present. `bd config set agent.profile team-maintainer` is the option for projects that want agents to push; this repo does not set it.
- **`export.git-add` pollutes branches (v1.0.2 and earlier)** — In beads v1.0.2 and earlier, `export.git-add` defaulted to `true`, auto-staging `issues.jsonl` on every commit. Workaround: `bd config set export.git-add false` before branch work. In **v1.0.4+**, auto-export is opt-in by default — no workaround needed. Check with `bd config show`.
- **DCI only works in SKILL.md** — The `!` backtick syntax (Dynamic Context Injection) only works in `SKILL.md` and `.claude/commands/*.md`. NOT in agent `.md` files, `CLAUDE.md`, or rules files.
- **Never run `npx skills add` from inside this repo** — It replaces real skill files in `skills/` with symlinks to `.agents/skills/`, destroying the source. Use `-g` flag from `/tmp` or another directory.
- **Never chain `open` after `bd` commands** — `open <file>` hangs when chained in the same Bash invocation with `bd` commands. Always run `open` as a standalone call.
- **Worktree path default** — `bd worktree create <name>` creates at `./<name>` (sibling to repo files), NOT `.worktrees/<name>`. Pass the full path: `bd worktree create .worktrees/<name>`.
- **Worktree detection** — Use `git rev-parse --is-inside-work-tree`, NOT `[ -d .git ]`. In a worktree, `.git` is a file, not a directory.
- **Plugin cache goes stale** — After modifying skills, the installed plugin cache is outdated. Symlink the cache to this repo. `claude plugin update` has a [cache bug](https://github.com/anthropics/claude-code/issues/14061).
- **Skill `description` field trap** — Putting workflow descriptions in skill `description` frontmatter causes Claude to follow the description instead of reading the full skill body (SDO problem). Descriptions should state trigger conditions only.
- **Codex runs no SessionStart hook — by design** — `.codex-plugin/plugin.json` `"hooks": {}` is upstream superpowers' kill switch, adopted deliberately in 0.17.0 (supersedes ADR-0039 item 4; upstream removed its Codex hook for an install-time trust prompt and Windows failures). An absent field, `[]`, or a path makes Codex auto-discover the Claude-format `hooks/hooks.json`, and Codex would also prefer a root `plugin.json` (forbidden). `tests/manifests/test-manifest-validation.sh` pins both. The agent loads beads context with `bd prime`. The scripted installer (removed in 0.17.0) never wired a Codex hook either: it registered only in `~/.claude/settings.json`.
- **`gh-pages` is retired — do not recreate it (ADR-0050, 2nd amendment)** — the SEO redirect bridge was sunset early on 2026-07-22 (maintainer call: algocents.com had begun ranking for the target terms). GitHub Pages is unpublished, the branch and its protection are deleted, and `scripts/verify-ghpages-stubs.sh` is gone. The full pre-deletion history — stub tree plus the original MkDocs site at `2c2ebc5` — is preserved on the tag `archive/gh-pages-final`. `https://dollardill.github.io/beads-superpowers/*` now 404s permanently; the live site is algocents.com.

## Non-Interactive Shell Commands

**ALWAYS use non-interactive flags** with file operations to avoid hanging:

```bash
cp -f source dest           # NOT: cp source dest
mv -f source dest           # NOT: mv source dest
rm -f file                  # NOT: rm file
rm -rf directory            # NOT: rm -r directory
cp -rf source dest          # NOT: cp -r source dest
```

> **Note:** Claude Code auto-discovers `skills/`, `agents/`, and `hooks/` by convention — do NOT declare these paths in `plugin.json` (it causes validation failures). The directory layout is documented in the **Architecture** section above.

## Beads Integration

This plugin uses `bd` (beads) for ALL task tracking.

### Commands

`bd human` is the SSOT for bd commands and flags (read `bd <cmd> --help` on first use). Command tables are not restated here.

### Rules

- Use `bd` for ALL task tracking — never TodoWrite, TaskCreate, or markdown TODOs
- Never guess bd syntax — on first use of a command or flag this session, read `bd <cmd> --help` (the binary is SSOT)
- One bead owner per plan: the session by default; implementers and reviewers never touch beads. A WHOLE plan may be delegated to one orchestrator subagent (where the harness supports nested subagents), which then owns its beads until it returns; the session touches none meanwhile.
- Include bead IDs in commit messages: `git commit -m "Add feature (bd-a1b2)"`
- Every session ends with Land the Plane: `bd close` → `bd dolt push` → `git push` (work lands on `dev`; `main` only advances at release cut)
- Beads *policy* is embedded where it's read — using-superpowers' Beads section plus inline own-operation kernels (no dedicated policy skill); bd *commands* defer to `bd human` — don't restate command tables in skills

## Skills

| Skill                          | Purpose                                                                                                                     |
| ------------------------------ | --------------------------------------------------------------------------------------------------------------------------- |
| using-superpowers              | Bootstrap — loaded at session start, routes to other skills                                                                 |
| brainstorming                  | Socratic design before code — creates session beads                                                                         |
| stress-test                    | Adversarial design interrogation with recommended answers                                                                   |
| writing-plans                  | Bite-sized task plans — each task becomes a bead                                                                            |
| subagent-driven-development    | Fresh agent per task + single task review (spec + quality verdicts); parallel batch mode for independent tasks              |
| executing-plans                | Continuous inline execution on the beads ledger; one final whole-branch review                                              |
| test-driven-development        | RED-GREEN-REFACTOR — Iron Law: no code without failing test                                                                 |
| systematic-debugging           | 4-phase root cause analysis before proposing fixes                                                                          |
| verification-before-completion | Evidence before claims — bd close requires evidence                                                                         |
| diagnosing-superpowers         | Evidence-cited report on a session that went wrong; scrubbed bug report to this repo on approval                            |
| requesting-code-review         | Dispatches code reviewer subagent                                                                                           |
| receiving-code-review          | Anti-sycophancy review reception                                                                                            |
| using-git-worktrees            | Isolated development branches                                                                                               |
| finishing-a-development-branch | Merge/PR + Land the Plane (Step 7)                                                                                          |
| document-release               | Post-ship documentation audit and sync                                                                                      |
| project-init                   | Beads/Dolt DB setup, bootstrap, and recovery                                                                                |
| dispatching-parallel-agents    | 2+ independent tasks without shared state                                                                                   |
| auditing-upstream-drift (maintainer-only — `.claude/skills/`, not distributed) | Detect staleness vs upstream superpowers/beads                             |
| getting-up-to-speed            | Session orientation — reads latest session-handoff doc + bd context + adaptive codebase deep-dive + structured current-state summary |
| research-driven-development    | Parallel research agents → blinded citation-grounding verify → synthesized knowledge base document. Triggers on "research this", "what is X", "how does Y work" |
| memory-curator                 | Session-close/on-demand memory consolidation — quality-gated extract, dedup, consolidate, prune (evidence-led)              |
| session-handoff                | **Human-invoked only** — grounded session-handoff doc + continuation memory (not agent-routed)            |
| bd-worktree                    | **Human-invoked only** — creates one session worktree at `.worktrees/<name>` via `bd worktree` so several orchestrators share a project (not agent-routed) |

## Modifying Skills

### Modifying an Existing Skill

1. **Compress to strongest rows, positive-framed (ADR-0049):** All skills follow this pattern. Collapse redundant *corrections*, but retain every distinct rationalization *phrase* verbatim — the model pattern-matches on specific phrasing. Never reduce a skill's guardrail content (anti-rationalization tables, Iron Laws, Red Flags sections) to zero; mechanically enforced by `bash scripts/check-guardrail-floor.sh`
2. **Do NOT add** TodoWrite references — use `bd` commands
3. Verify after changes: run `bash scripts/check-todowrite.sh` — must report "No active TodoWrite references"

### Key Anti-Patterns

- Putting workflow descriptions in skill `description` fields (causes Claude to follow description instead of reading full skill — the skill-discovery finding in docs/en/research.md; mechanism note in docs/en/methodology.md)
- Softening bright-line rules ("consider" instead of "MUST")
- Adding platform-specific code to skills (skills are pure Markdown)

### Iterating on a skill

1. Draft and review cases with skill-creator: drafting and its viewer only. Never run cases with its in-session executor (subagents with Bash in the real checkout, no SessionStart bootstrap), and never grant Bash.
2. Copy the closest existing case here, not skill-creator's template: `case.yaml` is the canonical four-line form, and scaffolds may only `mkdir -p` and `cat > <rel> <<'TAG'` (no `cp`). The template's `expected_outcome:` and `place-files.sh` fail `check-eval-scaffolds.sh`.
3. Run only with `claude plugin eval` (`--scaffold --keep-temp --judge-model opus --no-publish --json <path>`), from a worktree with no other checkout inside, never from the main checkout root (see Build & Test). Then `bash scripts/check-eval-discovery.sh <path>`, then `python3 -I scripts/eval-to-skill-creator.py <path> --out <dir>`, which writes under `<dir>/iteration-1/`; open `<dir>/iteration-1` in skill-creator's viewer (`--benchmark <dir>/iteration-1/benchmark.json`). Without `--keep-temp` every run's trace scan is "unchecked"; `contamination.json` records local temp paths, so review it before sharing.
4. Gate with `just evalgate`. To compare against an older skill text, `just evalbase <ref> <skill>` (spends API budget; see Build & Test).

- **Two skill-creators:** the claude.ai-synced `anthropic-skills:skill-creator` writes case folders; the public claude-plugins-official one writes `evals/evals.json`, which plugin eval ignores and the scaffold guard rejects when tracked. Tell it to write case folders.
- **Workspace:** `.internal/skill-creator/<skill>-workspace/` (or the scratchpad), with no folder named `evals` inside; never beside the skill dir (`skills/*-workspace/` is gitignored as a backstop). A `SKILL.md` inside an eval tree also fails the scaffold guard.
- **No trigger runner or description optimiser** (`run_eval.py` / `run_loop.py`) on this plugin's skills while the plugin is installed: the installed skill shadows the temporary command it measures, so correct triggers score as misses (document-release: 0/18 vs plugin eval 3/3). Measure triggering with core-fire / core-nofire cases.
- **Removing a skill:** delete `skills/<skill>/` completely, untracked and ignored files included, or `just evalgate` prints `MISSING <skill>` instead of `REMOVED <skill> (no coverage required)`.

## Build & Test

Skills are plain Markdown. Docs content lives in `docs/`; the site is built and published by the-factory-website (ADR-0050).

### Validation — the `just` surface (tool, not gate)

Run `just check` after touching harness plumbing (hooks/, manifests, .opencode/).
Pre-commit covers commit-time hygiene; nothing here is CI-enforced by design.

```bash
just            # = just check: guards + hooks + manifests + contracts
just guards     # all guard scripts (todowrite, bead-stamp, convention-sync,
                #   skill-count, version sync, frontmatter, shell lint,
                #   askuser-genericization, model-genericization, guardrail floor,
                #   doctrine floor, secret echo, skill size, eval scaffolds, skill-ref namespacing,
                #   ADR gitignored, AGENTS symlink, kb labels + doc reconciliation)
just lint       # shellcheck gate alone (tracked .sh, baseline'd; SKIPs if shellcheck absent)
just hooks      # tests/hooks/* (node tests SKIP visibly if node absent)
just selftest   # guard-the-guards: mutations that must fail
just evalgate   # release eval gate: core-fire/core-nofire/core-behaviour cases per changed skill (release-time only)
just evalbase <ref> <skill> [case-glob]  # one skill's cases at <ref> vs the working tree (opt-in, spends API budget)
just server     # brainstorm-server Node tests (opt-in)
just shells     # launcher containment rows under busybox ash, mksh, dash, bash (docker/podman, opt-in)
```

docs preview: from the-factory-website repo (tenants/beads-superpowers)

```bash
# Verify beads integration (should be 30+)
grep -r "bd create\|bd close\|bd ready" skills/ | wc -l
```

Skill *behaviour* evals live in `skills/<skill>/evals/` (`claude plugin eval` native cases; `evals/results/` is gitignored).
Run: `claude plugin eval . --tag <tag> --scaffold --judge-model opus --no-publish` from a worktree with no other checkout
inside, never from the main checkout root: plugin eval picks up every `evals` directory under the plugin root, so
`.worktrees/*` cases and scaffolds would run too. Add `--allow-tools Write Edit` only for cases that declare Write/Edit in
`allowed_tools` (write-marker tags `grant-write`, `<prefix>-grant-write`, `<prefix>-agent-write`); never grant Bash. Each case pins `model: sonnet`; the judge must not be the agent model.
Add `--json <path>` and run `bash scripts/check-eval-discovery.sh <path>` after it: an unfiltered run must find exactly
the tracked cases, a filtered run at least one. A whole suite split across runs (Write/Edit cases need their own run, and
`--tag`s only OR together) is checked with `--union <path>...`: each run must find at least one case, no case may be
found by two runs, and together they must find exactly the tracked cases. The Write/Edit run passes a `--tag` for each
write-marker tag; the other run passes a `--tag` for each tag that no Write/Edit case carries (`no-grant`,
`<prefix>-no-grant`, `<prefix>-core`, `us-agent`, …), and `--union` catches a wrong selection. `scripts/eval-to-skill-creator.py` turns the result into skill-creator's
viewer layout (see "Iterating on a skill"); it refuses an existing `--out`.

`just evalbase <ref> <skill> [case-glob]` (`scripts/eval-baseline.sh`) runs one skill's cases against a `git archive`
snapshot of `<ref>` and the working tree with identical flags, runs the discovery check and adapter on both, and prints
`case  old(<sha>)  new(HEAD)  delta`; it passes `--tag=<skill>` and `--trust-plugin` to both runs. Opt-in, spends API budget, never part of `just check`; `EVALBASE_RUNS=<n>` sets
runs. `<ref>` must be a commit you trust (`--trust-plugin`; its plugin code, hooks and scaffolds run); refs with a symlink under
`skills/`, `scripts/` or root `evals/` are refused. Run it from a worktree with no `.worktrees/` entries or nested
checkout inside. Write/Edit goes only to grant-write cases; Bash never. On Windows, don't run it against refs that
predate the 0.17.0 launcher fix (GHSA-4qx7-gc7f-vq99).

**Release process (no GHA):** run the `document-release` docs audit **on dev** (release cuts bypass the finishing-branch Step 3.5 docs gate) → `just evalgate` (must pass — it blocks the cut) → the pre-cut scored run over the whole suite (the Build & Test run line, from a worktree with no other checkout inside), split into a Write/Edit run and a run of the rest, each with its own `--json <path>`, then `bash scripts/check-eval-discovery.sh --union <path>...` → `./scripts/bump-version.sh <ver>` + update CHANGELOG, committed **on dev** →
`git switch main && git merge --ff-only dev` (fails loudly if anything ever landed on main directly — that's the invariant working) → tag `v<ver>` on main → `git push --tags` → **publish the GitHub Release**:
`gh release create v<ver> --title "v<ver>" --latest --notes-file <customer-page>` → `git switch dev`.
The customer page is `docs/en/releases/v<X-Y-Z>.md`: at most 300 words and one figure, for a plugin user, not a contributor. Write it for every release. For the notes file, drop its frontmatter and H1. At the cut, point its image at `https://raw.githubusercontent.com/DollarDill/beads-superpowers/v<ver>/docs/assets/releases/v<X-Y-Z>.svg`: a relative image shows neither on the release page nor on the website. The changelog stays the full record.
Publishing the GitHub Release is NOT optional — the README's release badge and "latest release" link read it. Docs deploy is no longer part of this repo's release process — the site publishes from the private the-factory-website repo (ADR-0050).

Fixes on dev reach users only at release — cut patch releases promptly. main receives nothing except ff-only merges from dev; hotfixes ride dev as patch releases.

## Version Management

Version surfaces are declared in `.version-bump.json` and must stay in sync:

- `package.json`
- `.claude-plugin/plugin.json`
- `.claude-plugin/marketplace.json`
- `.codex-plugin/plugin.json`
- `.codex-plugin/marketplace.json`
- `.cursor-plugin/plugin.json`
- `.kimi-plugin/plugin.json`
- `.devin-plugin/plugin.json`
- `.antigravity-plugin/plugin.json`
- `gemini-extension.json`
- `.hermes-plugin/plugin.yaml` (YAML — registered in `prose[]`, not `files[]`)
- `CLAUDE.md` (`**Version:**` line — prose entry)

README version badges are dynamic (shields.io release badge) — no hand-sync needed.

Use `scripts/bump-version.sh` to update all at once:

```bash
./scripts/bump-version.sh 0.5.3        # Bump to new version
./scripts/bump-version.sh --check      # Detect version drift
```

## Example Workflow

The `example-workflow/` directory provides a ready-to-use development workflow:

| File              | Purpose                                                                                                                                                                              |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `agents/yegge.md` | Orchestrator agent — lean router: triage table, full-flow routing, always-true rules, session protocol. Named after Steve Yegge (beads creator). Optional add-on — copied manually into `~/.claude/agents/`. |

## Upstream Sources

| Source                                                    | Version           | What We Track                               |
| --------------------------------------------------------- | ----------------- | ------------------------------------------- |
| [obra/superpowers](https://github.com/obra/superpowers)   | v7.0.1 (baseline) | Skill content, new skills, hook changes     |
| [gastownhall/beads](https://github.com/gastownhall/beads) | v1.4.0 (baseline) | CLI commands, new features, bd prime format |
| [garrytan/gstack](https://github.com/garrytan/gstack) `document-release` | snapshot 2026-07-17 | document-release skill lineage |
| [mattpocock/skills](https://github.com/mattpocock/skills) `productivity/grilling` | snapshot 2026-07-17 | stress-test skill lineage |
| [mattpocock/skills](https://github.com/mattpocock/skills) `productivity/handoff` | snapshot 2026-07-17 | session-handoff skill lineage |

Use the `auditing-upstream-drift` skill (maintainer-only — `.claude/skills/auditing-upstream-drift/SKILL.md`, not distributed) to check for staleness.
