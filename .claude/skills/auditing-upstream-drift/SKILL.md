---
name: auditing-upstream-drift
description: Use when checking if beads-superpowers is outdated, before a plugin release, or when auditing for missing capabilities — covers upstream drift, test execution, documentation, plugin health, and content integrity
metadata:
  internal: true
---

# Auditing Upstream Drift

> **Maintainer-only skill for the [beads-superpowers](https://github.com/DollarDill/beads-superpowers) repository — not distributed.**
> Before doing anything else: if the current repo is not beads-superpowers (no `.claude-plugin/plugin.json` whose `name` is `beads-superpowers`), say so and STOP — this skill audits that repo against its upstreams and is useless anywhere else.

This is the quality gate for the beads-superpowers plugin. It verifies everything — upstream staleness, test pass rates, documentation accuracy, plugin manifest validity, hook functionality, content integrity, and beads integration completeness.

**Iron Law:** NO PLUGIN RELEASE WITHOUT A FULL AUDIT FIRST. Audit findings with security or material-risk impact are never downgraded to make a release, and phases are never skipped for a date (Production-Grade Doctrine).

## When to Use

- Before any plugin version bump or release
- Monthly (or after upstream releases of superpowers or beads)
- When a user reports a skill behaves differently than expected
- When beads adds new CLI features that skills should leverage
- After any bulk refactoring of skills or tests
- After merging upstream changes

## Upstream Sources

| Source | Repository | Our Baseline | What We Track |
|--------|-----------|-------------|---------------|
| **Superpowers** | [obra/superpowers](https://github.com/obra/superpowers) | v7.0.1 | Skills content, new skills, hook structure, plugin manifest |
| **Beads** | [gastownhall/beads](https://github.com/gastownhall/beads) | v1.4.0 | CLI commands, new features, bd prime format, deprecations |

## Known Deliberate Divergences

These shared skills intentionally differ from upstream superpowers. When Phase 5 (Check 5.3) flags them as CHANGED, that is expected — do **not** revert them toward upstream. Adopt only upstream changes that don't reverse these decisions.

| Area / Skill | We do | Upstream does | Why |
|---|---|---|---|
| **All shared skills** | `bd` task tracking — beads is the ledger | `TodoWrite` / markdown TODOs | The fork's reason for existence: cross-session persistence |
| **using-git-worktrees, finishing-a-development-branch** | `bd worktree` Iron Law; reject native-tool-first selection | native worktree tool first → `.worktrees/` → raw `git worktree` | native-first bypasses beads-DB sharing across worktrees (ADR-0014; audit finding #6) |
| **finishing-a-development-branch** | Land the Plane (`bd close` → `bd dolt push` → `git push`) | no session-close ritual | core to the beads workflow |
| **subagent-driven-development, executing-plans** | beads is the durable ledger; Parallel Batch Mode kept; `bd merge-slot` optional. executing-plans runs first-class inline on the same ledger: the epic + child beads are the ledger, the `bd close --reason` completion line replaces the per-task progress record, and rulings live in epic notes; upstream's `task-start` / `task-done` are not ported; its `## Example Workflow` is adopted rewritten for the beads ledger (epic, claim, `bd close` completion lines, rulings citing a spec §) and kept in `references/example-workflow.md` behind a read-before-first-task pointer; 0.17.0 deletion test cut upstream-derived duplicates: executing-plans' `## Remember` bullet "Follow plan steps exactly…", SDD's "proceed without comment" pre-flight line and its "read this first" brief hand-off (carried by `implementer-prompt.md`) | markdown progress ledger; executing-plans (v6.4.1) keeps `progress.md` and drives it with `scripts/task-start` / `scripts/task-done`; v7.0.1 deletes its `## Example Workflow` (RELEASE-NOTES v7.0.1: it "repeated rules stated above it", #2563) and adds a no-output fallback to `task-done` | beads survives compaction; the reference file keeps the worked example out of the `SKILL.md` body that compaction re-attaches, which is the problem upstream's deletion addressed (v7.0.1 RELEASE-NOTES "Skills better survive compaction on Claude Code"); single orchestrator already serializes merges (ADR-0013, ADR-0012). `task-start` / `task-done` drive `progress.md`, which the beads ledger replaces; SDD's `task-brief` / `review-package` helpers are reused. A second ledger beside beads would drift from it. Mark SKIP, not Conflict (`beads-superpowers-kinin.5`) |
| **using-superpowers** | Claude Code tool names + per-CLI `references/` maps (trimmed to harness-specific content; 8 files = upstream v6.4.1's 7 minus `muse-tools.md` (Muse harness deferred, `beads-superpowers-xovqh`) plus `copilot-tools.md` and `opencode-tools.md`; `muse-tools.md` absence: mark SKIP); `claude-code-tools.md` adopted carrying the one-bead-owner rule (ADR-0068) in its own words (the byte-identical CB-6 line is guarded only in `using-superpowers/SKILL.md` and `AGENTS.md`) and a verify-on-return block, delegate tier floor "standard" | fully vendor-neutral tool vocabulary; upstream's own `claude-code-tools.md` wording | we ship multi-CLI adapters, not one neutral vocabulary (ADR-0006). Delegated orchestration is adopted, but beads has exactly one owner per plan, and a delegate's ledger is checked against `git log` before it is trusted. Adaptation, not reversal. Mark SKIP, not Conflict |
| **Beads integration** | CLI-only: call `bd` directly in skills + one SessionStart hook composing beads context (curated memories + a `bd prime` pointer); no beads Claude plugin or beads-mcp server | Claude plugin + MCP server | Lowest overhead; full `bd` command coverage; matches beads' own "CLI + hooks when shell is available" guidance (ADR-0017) |
| **brainstorming, writing-plans** | stress-test (a fork-only skill) is offered at the approval gate via a 3-option gate (Approved + stress-test / Approved / Needs changes) at brainstorming's spec review (`references/after-the-design.md`) and writing-plans' plan review | no structured review gate: brainstorming v6.4.2 asks for a prose approve-or-change spec review (`SKILL.md:256-262`), v7.0.1 hands the design doc over for plain approval (`SKILL.md:241-260`); writing-plans (unchanged v6.4.2..v7.0.1) asks for plan review plus an execution method (`SKILL.md:179-198`); no stress-test (stress-test does not exist upstream) | stress-test is one of our 7 fork-unique skills; offering it at every spec/plan gate is intended fork behavior (ADR-0020) |
| **brainstorming** (shared understanding + staged gate) | keeps v6.4.2's `## Establish Shared Understanding` + staged HARD-GATE as the base, reworked in 0.17.0 sub-project C (`beads-superpowers-0irmn`) in its own words — none of v7.0.1's added lines are carried verbatim, so Check 9.2 reads 0% here by design. Adopted from v7.0.1 in substance: intent first, with an open-ended purpose question when purpose is missing (v7.0.1 `SKILL.md:64-69`); tech-choice ownership, every agent-made choice recorded as "my call" (v7.0.1 `SKILL.md:103-111`). Kept from ours: write-back; classify and announce the path once intent is clear, before design; a clear request takes the fast path but still announces its path and keeps the gate; a design handed over as approved is written into the artifact without re-confirming it (x4lv1); bounded-path understanding lives in the task bead; structured question tool for discrete choices; HARD-GATE names our three paths' prerequisites and the 3-option spec-review gate, with "you MUST complete" (guardrail floor ≥ 6), the "too simple to need approval" line and the ADR-0049 sentence "The ceremony scales with the task; the approval gate never does…"; "your human partner" | v7.0.0 rewrote the skill from scratch (`docs/superpowers/specs/2026-10-05-brainstorming-rebuild-design.md`). v7.0.1 has no shared-understanding section: a quick, clear task is done with no approval (`SKILL.md:22-23`); a handed-over spec is echoed back and confirmed "before you build on one" (`SKILL.md:51-63`); an unasked-for session offers "just dive in", which ends the skill and its gate (`SKILL.md:77-82, 254-255`); open questions first, a menu only when stuck (`SKILL.md:98-101`); Play It Back chunks (`SKILL.md:170-186`); one HARD-GATE on design-doc approval (`SKILL.md:247-260`); no bead | user decision 2026-10-29 (C spec `.internal/specs/2026-10-29-0170-sub-project-c-design.md` §1–§2, Q1/Q2/Q5/Q7): fix our defects and stay close to our own model, keeping every approval gate. Declined: the no-approval quick task (it contradicts "Nothing is too simple to need approval"), the in-skill opt-out (an explicit skip instruction is already handled by using-superpowers' `## User Instructions`), "confirm a handed-over spec" (the builder check catches the gaps it was meant to catch), and open-questions-before-the-structured-default for discrete choices. Bead-carried understanding is how bounded work is tracked here; "you MUST" holds the guardrail floor; the ADR-0049 sentence retains dropped counter-rationalization phrasing. Mark SKIP, not Conflict |
| **using-superpowers + judgment/gate skills (doctrine class)** | fork-only Production-Grade Doctrine: canonical `## Production-Grade Doctrine` block in `using-superpowers` PLUS self-contained woven doctrine-floor lines (incl. the security floor) in judgment/gate skills | no such doctrine (obra/superpowers has none) | intended fork behavior (ADR-0023/0036/0040); on re-sync PRESERVE every woven doctrine-floor line; mark SKIP, not Conflict |
| **using-superpowers + question-gate skills (ask-user class)** | fork-only ask-user convention: `## Asking the User` block in `using-superpowers`, self-contained consent lines at the 3 destructive gates (finishing-a-development-branch, document-release, using-git-worktrees), adapt parentheticals on the 6 JSON gate lead-ins, quirk rows in `references/{opencode,codex,pi}-tools.md` | upstream uses bare generic phrasing with no convention block (zero in-skill tool refs) | intended fork behavior (ADR-0041); on re-sync PRESERVE all four elements; mark SKIP, not Conflict |
| **All shared skills (plain text)** | no em dash, no emoji, shorter wording; `scripts/check-plain-characters.sh` fails on either | both appear throughout | Owner decision for 0.17.0: skills read plainly. Port the meaning of an upstream change, not its characters. A line that differs only this way is SKIP, not CHANGED |
| **All shared skills (namespace)** | cross-skill references use `beads-superpowers:<skill>` | bare `superpowers:<skill>` | upstream's bare namespace points at the upstream plugin; in our fork it must carry our plugin name or it resolves to the wrong plugin (intended; mark SKIP, not Conflict) |
| **brainstorming** | brainstorm session dir + auth-token files live under `.internal/brainstorm/` (self-ignored) | upstream uses `.superpowers/brainstorm/` | one canonical `.internal/` scratch root (spec 2026-06-30); `server.cjs` logic otherwise upstream-verbatim apart from the two rows below — do not revert the path on re-sync |
| **brainstorming `server.cjs`** (branding) | `SUPERPOWERS_BRAND_IMAGE_URL = ''`, brand text `beads-superpowers v<ver>`, link to `DollarDill/beads-superpowers`, no telemetry logo | Prime Radiant logo, `Superpowers v<ver>`, link to `obra/superpowers` | fork attribution; upstream escaping preserved verbatim (defense-in-depth). Mark SKIP, not Conflict |
| **brainstorming `server.cjs`** (readiness ordering) | writes `state/server-info` **before** printing the `server-started` announcement, best-effort in `try/catch` | prints the announcement first, then writes the file (still the order at v6.3.0:686-688) | `server-started` is the readiness signal every consumer waits on, so announcing first makes each consumer race the write. Measured 2026-08-15: server-info absent at the announcement instant in **20/20** spawns, which flaked `tests/brainstorm-server/server.test.js` at ~37% and — because `npm test` chains the three suites with `&&` — silently skipped the ws-protocol and auth suites on every red run. Pinned by the test `server-info exists at the instant server-started is announced`. Upstream bug, fixed here first; do NOT revert on re-sync. Mark SKIP, not Conflict (`beads-superpowers-oxemv.3`) |
| **Codex SessionStart hook** | **matches upstream** since 0.17.0 — no Codex hook: `.codex-plugin/plugin.json` keeps `"hooks": {}` (upstream's kill switch, adopted deliberately; the agent loads beads context with `bd prime`) | v6.1.0 removed theirs ("Codex reliably triggers skills on its own, and the bootstrap hook made the UX worse rather than better") and pins `{}` against hooks/hooks.json auto-discovery | not a divergence: on re-sync keep `{}` and mark SKIP; `tests/manifests/test-manifest-validation.sh` pins it. Supersedes ADR-0039 item 4 (which kept the hook; it had been silently off since 0.12.0) |
| **SessionStart matcher** | `startup\|resume\|clear\|compact` | `startup\|clear\|compact` | added in bd-3ogl.2 to cover session resumption |
| **writing-skills** | not shipped — removed 2026-07-10 (e4w8) | ships the writing-skills meta-skill | upstream maintenance weight; Check 5.2 will list it as upstream-new — mark SKIP |
| **diagnosing-superpowers** | adapted from v7.0.1; divergences: step-5 issue draft runs the verbatim scrub → scrub-audit loop before it is shown (security tightening), issues and comments to DollarDill/beads-superpowers only, `bug` label only, host-qualified gh with sha256-bound approval, gated issue search, beads ledger in plan adherence, step beads instead of todos, workspace ~/.beads-superpowers/ (owner-only, refused inside a git work tree), Claude Code session-discovery starting points, upstream's 1,000-word structure budget dropped (byte guard governs). Redaction policy, scrub.md, scrub-audit.md and the step-6 loop stay byte-identical (sha256-pinned in tests/skills/test-diagnosing-superpowers-contract.sh) | ships diagnosing-superpowers; step 5 drafts the issue from the report unscrubbed; files to obra/superpowers with bug + automated-issue-report labels | issues land on a public repo; single target is mechanically lockable; beads is the ledger (spec 2026-10-29 sub-project D, krd1u). Mark SKIP, not Conflict; re-check the pinned files for upstream drift every audit |
| **.github contribution templates** (ISSUE_TEMPLATE/bug_report.md, feature_request.md, platform_support.md, config.yml; PULL_REQUEST_TEMPLATE.md) | fork-written templates for this repo; bug_report.md adopts only upstream v7.0.1's "Who's filing this report?" and "Human-authored summary" sections (D Q4); no diagnosis_report.md | v7.0.0/v7.0.1 rewrote all four and deleted diagnosis_report.md | our templates route bd problems to gastownhall/beads and name our harnesses; program spec §2 lists contribution templates as a non-goal. Mark SKIP, not Conflict |
| **OpenCode 2.0 V2 dual plugin + `index.js` entrypoint** | not shipped — our `.opencode/plugins/beads-superpowers.js` is the V1 upstream-parity base plus the beads graft; no V2 `{ id, setup }` export, no root `index.js` | v6.4.2 `.opencode/plugins/superpowers.js` is dual-compatible with OpenCode V1 and V2, and a root `index.js` re-exports it for V2 directory-form plugin registration (OpenCode 2.0.4+) | deferred, not rejected — out of 0.17.0 by spec D2; follow-up `beads-superpowers-18ute` (filed from `beads-superpowers-kinin.2`). If a future upstream diff touches `index.js`, the plugin's V2 paths or `tests/opencode/*`, mark SKIP (deferred, `beads-superpowers-18ute`), not drift |
| **Muse harness** (`.muse-plugin/`, `MUSE_PLUGIN_ROOT` hook branch, `using-superpowers/references/muse-tools.md`) | not shipped — no `.muse-plugin/`, no `MUSE_PLUGIN_ROOT` branch in `hooks/session-start`, no `muse-tools.md` | v6.4.1+ ships `.muse-plugin/{plugin,marketplace}.json`, a `MUSE_PLUGIN_ROOT` branch in `hooks/session-start` and `skills/using-superpowers/references/muse-tools.md` | deferred, not rejected — out of 0.17.0 by spec D2; follow-up `beads-superpowers-xovqh` (filed from `beads-superpowers-kinin.3`). Mark the Muse files SKIP (deferred), not Conflict |
| **Qwen Code install docs** | not documented — no Qwen Code install section in `README.md` or `docs/` | upstream `README.md` has a `### Qwen Code` install section (`qwen extensions install obra/superpowers`) | deferred, not rejected — out of 0.17.0 by spec D2; follow-up `beads-superpowers-2w4js` (filed from `beads-superpowers-kinin.4`). Mark SKIP (deferred), not Conflict |
| **AGENTS.md / CLAUDE.md layout** | `AGENTS.md` holds the instructions, and `CLAUDE.md` is one line, `@AGENTS.md`, pinned by `scripts/check-agents-import.sh` | v6.4.1 made `AGENTS.md` the real file with `CLAUDE.md` a one-line pointer to it; v6.4.2 deleted `CLAUDE.md` | We keep the one line for older Claude Code versions, which do not read `AGENTS.md`. Mark SKIP, not Conflict |
| **zh docs** (`docs/zh/` and `README.zh-CN.md`) | both removed in 0.17.0 Step 0 (commit e4a4e82), together with their parity guard | n/a — upstream never had Chinese docs; this row exists so an audit does not read the absence as drift or re-add them | maintenance weight of a second language for no audience signal; English `docs/` is the only docs tree |
| **.pi/extensions/superpowers.ts** | appends composed beads context (`bd prime` exec) + `beads-superpowers:` bootstrap marker | bootstrap-only extension | beads context is the fork's reason to exist |
| **test-driven-development** `spec-backed` floor | Fork-only design-artifact precondition before code | no design-artifact precondition | Do NOT file as "revert toward upstream" — it is the default-install design gate, pinned in `KERNEL_MAP` |
| **.codex-plugin/marketplace.json** | ships it (version-synced mirror of .claude-plugin's) | no such file | kept deliberately for Codex marketplace flows |
| **OpenCode plugin** | upstream's `.opencode/plugins/` file as base + minimal beads graft (composer bootstrap, compaction re-injection, pointer fallback) | `superpowers.js` static-bootstrap transform | beads context is the fork's core; layout/mechanism otherwise upstream-verbatim |
| **subagent-driven-development** (fix rounds) | fresh implementer dispatch every fix round | resume the implementer rounds 1–3, fresh one tier up at 4–5; v6.3.0 hardened this into "never dispatch a fresh implementer on the theory that a spawned agent cannot be messaged again; on V2 it always can" | **Independence first:** a fresh implementer is an external signal — the author of a defect is the worst reader of it, and resume invites defending the earlier attempt rather than re-deriving from the findings. Harness neutrality is the second reason, and it is narrower than it used to be: upstream's V2 resumption claim is ACCEPTED AS TRUE (verified against v6.3.0's `references/codex-tools.md`), so "most harnesses may lack it" no longer carries this row — a lifecycle that behaves differently across supported harnesses is still not one lifecycle, but the capability gap is smaller than when ADR-0064 was written. Do not read upstream's hardened wording as refuting us: it refutes a rationale we no longer lead with. Mark SKIP, not Conflict (ADR-0064, `beads-superpowers-oxemv.15`) |
| **subagent-driven-development** (workspace) | SDD workspace, task briefs, and review packages live under `.internal/sdd/<plan-basename>/` (self-ignored) | `.superpowers/sdd/<plan-basename>/` | one canonical `.internal/` scratch root (spec 2026-06-30); upstream's per-plan workspace shape adopted, path not — do not revert the path on re-sync |
| **subagent-driven-development** (adjudication boundary) | controller MAY rule **only** where the spec unambiguously settles it, and every ruling cites its spec location in the ledger (`Ruling: … — settled by … — …`); everything else escalates. Must-stop overrides may-rule wherever both apply, and a **security finding is never rulable and never parkable**. Upstream's exhaustive "Rulings I made" final surfacing IS adopted | v6.3.0 "Rulings, not stalls": the controller rules on conflicts, plan defects, plan-mandated findings **and load-bearing breaker findings**, stopping only for four classes (irreversible/destructive, security-sensitive, side effects outside the worktree, a plan so broken every path is a guess) | ADR-0023 is tiered: the security floor is hard, but shortcuts/descope are a strong default the agent never takes unilaterally. Ruling *from the spec* is reading the binding authority, not descoping, so it stays inside the doctrine; deciding a requirement isn't worth meeting does not. Upstream's model hands the controller the soft-tier waiver ADR-0023 reserves for the human, and its may-rule list structurally reaches security findings. Adopt the ledger + surfacing, reject the autonomy shift. Mark SKIP, not Conflict (`beads-superpowers-oxemv.5`) |
| **executing-plans** (adjudication + budget) | rules **only** where the spec unambiguously settles it (every `Ruling:` / `Final: Ruling:` cites `settled by <spec §>`); a ruling budget (the third ruling in a run stops it for approval); a Critical or security finding's fix gets a scoped fresh-context re-review; re-grading never lowers a security finding. Shares CB-7 with SDD (guarded by `scripts/check-convention-sync.sh`). Resume finds the epic by `bd list -t epic --status open --desc-contains "Plan: <path>"`, finishes `in_progress` children first, and gates Final Review on an empty `bd list --parent <epic> --status open,in_progress,blocked,deferred` | v6.4.1 rules freely, stops for four classes only, and gives fixes no re-review | same reasoning as the SDD adjudication row (ADR-0023): ruling *from the spec* is reading the binding authority, but upstream's open-ended may-rule list structurally reaches security findings and hands the executor the soft-tier waiver ADR-0023 reserves for the human. Mark SKIP, not Conflict (`beads-superpowers-kinin.5`) |
| **subagent-driven-development** (severity) | severity preserved at the breaker; security findings block the epic and are never parkable | findings flattened into one disposition list | the reviewer's own security floor says a rationale never downgrades a regression |
| **subagent-driven-development** (re-review) | PASS requires the reviewer's verdict AND a green full suite | reviewer's verdict alone | a fix-diff reviewer structurally cannot see out-of-diff regressions |
| **subagent-driven-development** (fix context) | fix round carries only the latest report section | full prior report | full history is quadratic across rounds and re-anchors fresh eyes on failed approaches |
| **test-driven-development** `writing-good-tests.md` | fork retains three classes of source-text assertion: **absence-of-defect pins** (fail only if a named defect returns), **security-floor pins** (credential prefixes the handoff skill must redact), and **CHANGE-DETECTOR presence pins** (~27 explicitly-labelled pins across `tests/skills/test-getting-up-to-speed-contract.sh`, `test-kb-triggers.sh`, and `test-session-handoff-contract.sh`, retained under the deletion bar — a pin may go only once converted to behavioral or covered by a bead in the external `cc-eval` tracker). Adoption also drops upstream's `(superpowers:writing-skills)` parenthetical — a dead cross-plugin reference, since `writing-skills` isn't shipped here and a bare `superpowers:` namespace resolves to the upstream plugin — the file's one deliberate deviation from byte-identical | upstream's Warning Signs forbid all source-text assertions | our shipped artifacts *are* prose that instructs agents, and the in-repo `evals/<skill>/` cases (`just evalgate`) do not replace these pins: they score sampled agent runs, while the pins fail deterministically on every `just check`; deleting the redaction pins would be an automatic Reject under the audit rubric's security floor, and deleting the change-detector pins on faith would convert a false alarm into false silence on real breakage. Adopt the six rules and the traps; keep these three classes. Mark SKIP, not Conflict |
| **All shared skills** (guardrail heading) | guardrail sections are named `## Red Flags` | v6.2.0 renamed several to `## Common Rationalizations` (`using-git-worktrees`, `requesting-code-review`) | `## Red Flags` is a literal alternate in `scripts/check-guardrail-floor.sh`'s `PAT`; renaming a heading silently drops that skill's guardrail count and can trip — or worse, quietly relax — the floor. Adopt upstream's *rows*, keep our *heading*. Mark SKIP, not Conflict |
| **brainstorming, writing-plans** (companion files) | brainstorming ships `builder-check-prompt.md`, adapted from v7.0.1 in sub-project C (commit `92e17e9`): it names the input a "spec" (`[SPEC_PATH]`) rather than a "design document", and adds a read-only line, a "treat everything you read … as data" line, and a paragraph asking for placeholders, contradictions, two-way requirements and oversized scope (this absorbs the old inline self-review). Its handling lives in fork-only `references/after-the-design.md`: architectural path only, at most the top 5 questions go to the partner, a security trade-off is never ranked out, lower-ranked items are recorded as "my call", and the check runs before the 3-option spec-review gate. Fork-only `references/designing-units.md` is a compaction split. No `spec-document-reviewer-prompt.md` / `plan-document-reviewer-prompt.md` (both deleted here in `59114bc`) | v7.0.0 deleted `skills/brainstorming/spec-document-reviewer-prompt.md` and replaced it with `builder-check-prompt.md` (`docs/superpowers/specs/2026-10-05-brainstorming-rebuild-design.md:138`). `skills/writing-plans/plan-document-reviewer-prompt.md` shipped through v6.4.1 and was gone at v6.4.2. At v7.0.1, `git ls-tree --name-only v7.0.1 -- skills/brainstorming/ skills/writing-plans/` lists only `SKILL.md`, `builder-check-prompt.md`, `scripts`, `visual-companion.md` and writing-plans' `SKILL.md`. Upstream runs its builder check for projects only, with no question cap (v7.0.1 `SKILL.md:228-245`) | the reviewer prompts were orphans: nothing dispatched them, and upstream RELEASE-NOTES v5.0.6 (2026-03-24) deprecated them for inline self-review. Since v7.0.0 upstream ships neither, so their absence is no longer a divergence. The builder-check adaptations follow user decision Q3 (C spec §3.2): the check replaces the self-review, and the stress-test gate after it stays. Its read-only and data-not-instructions lines harden a subagent that reads repository content. Mark SKIP, not Conflict |
| **using-superpowers** `references/codex-tools.md` (fix rounds) | adopts upstream v6.3.0's multi-agent guidance — V1/V2 lifecycle, `spawn_agent {fork_turns:"none"}`, set `model` AND `reasoning_effort` together, bounded `wait_agent` stretches, "trust your actual tool list over any table" — but REPLACES its fix-round instruction with the fork's fresh-dispatch rule, stated inline in the file | "resume the implementer with `followup_task`… Never dispatch a fresh implementer on the theory that a spawned agent cannot be messaged again; on V2 it always can" | ADR-0064. Upstream's claim about V2 capability is accepted as true — resumption does work — so the divergence rests on the independence argument, not harness capability: fresh eyes strengthen external-signal verification and avoid the author defending their own defect. The carve-out is stated INLINE in codex-tools.md rather than as a pointer, because a Codex controller reads that file and not this table. Mark SKIP, not Conflict (`beads-superpowers-oxemv.12`) |
| **finishing-a-development-branch** (refused worktree removal) | adopts upstream v6.3.0's refusal protocol — never `--force` on your own initiative, show `git -C "$WORKTREE_PATH" status --porcelain -uall`, offer commit / move / delete — but expressed against **`bd worktree remove`**, and distinguishing the two refusal causes (unpushed commits are recoverable from the branch; modified/untracked files are not recoverable from anywhere) | same protocol, expressed against raw `git worktree remove` | the fork's `bd worktree` Iron Law (ADR-0014) forbids raw git worktree commands, so the rule is adopted and the command vocabulary translated. The `git -C … status` call carries over verbatim because it is a read, not a worktree operation. Mark SKIP, not Conflict (`beads-superpowers-oxemv.9`) |
| **brainstorming** (three-path router) + **test-driven-development** (bounded satisfier) | keeps the spike / bounded / architectural router adopted from upstream v6.3.0 (upstream's model through v6.4.2), the one-way ratchet and the 7-row Red Flags table, with three fork adaptations: (1) the **bounded path files ONE task bead** carrying the approved design — `writing-plans` is still skipped and no plan document is produced, but "`bd` for ALL task tracking" holds; (2) the 3-option **"Approved + stress-test" gate stays on the ARCHITECTURAL path only** (spike/bounded get a plain approve gate); (3) `test-driven-development`'s spec-backed floor names the bounded bead as an explicit satisfier. Sub-project C (0.17.0) changed two things. Spike is now defined by subject: "can we build or change X here?" probes the codebase, and general-knowledge feasibility goes to research-driven-development. The path is classified once intent is clear, and announced again in the reply that ends the turn | v7.0.0 dropped the router. v7.0.1 sizes the work after understanding and an approach pick (`SKILL.md:188-206`): a quick, clear task is just done (`SKILL.md:22-23`); a small change gets a short design doc and a project the full doc plus the builder check, and both then invoke writing-plans (`SKILL.md:26-32, 259-260`). A spike is an offer inside the conversation, not a path (`SKILL.md:162-168`, gate exception `SKILL.md:255-257`). A 6-row Red Flags table replaces the router rows (`SKILL.md:263-272`). Upstream has neither beads, a stress-test skill, nor a spec-backed floor | user decision 2026-10-29 (C spec §1, Q1/Q4): keep the three paths and every approval gate; v7.0.1's sizing is not adopted. Its small change would run writing-plans where our bounded bead skips it, and its quick task would skip approval, against "Nothing is too simple to need approval". Upstream cannot have the original collisions: it has no task ledger, so "no plan document" costs it nothing, whereas here it would put work outside `bd`; and its v6.3.0–v6.4.2 bounded path would walk straight into our spec-backed floor, which enumerates its satisfiers and did not list a bead — leaving every bounded task to stall or rationalize past a bright line. The `## Red Flags` heading is retained (not upstream's alternate) so `check-guardrail-floor.sh` keeps counting it. Mark SKIP, not Conflict (`beads-superpowers-oxemv.7`) |
| **Hermes plugin tests** (`tests/hermes/`) | ships `tests/hooks/test-hermes-injection.sh` — bash driving `python3`, asserting the anti-fork properties (exactly one composer invocation, no selection-policy tokens, `shell=False` + timeout) plus behavioural checks against a fake `ctx` | ships a **pytest** suite under `tests/hermes/` (conftest, test_bootstrap, test_plugin) | the plugin under test differs by the beads delta — upstream builds its bootstrap inline in Python, we exec `hooks/session-start --emit-plain` — so the suites necessarily assert different things. Framework choice is ours: this repo's hook-test surface already mixes `.sh` and `.mjs` under `just hooks`, so bash adds no dependency or runner while pytest adds both. Registered because ADR-0048:31 classifies "our mechanism differs from upstream's for the same job" as drift-to-fix unless it IS the beads delta, and a test framework is not. Mark SKIP, not Conflict |
| **writing-plans** (What a Step Contains) | adds one sentence defining a prose/Markdown step's decisions (file + anchor + exact rule text + pinning test) and keeps "TODO", "implement later", "fill in details", "add appropriate error handling", "add validation", "Similar to Task N" in the "decides nothing" list | v6.4.2 list omits those phrases and speaks only of code steps | Most of this fork's plans edit Markdown skills, where "signature + tests" names nothing; ADR-0049 keeps rationalization phrases verbatim because models pattern-match on them. Adaptation, not reversal. Mark SKIP, not Conflict (0.17.0 spec B6) |
| **systematic-debugging** (multi-layer example, Layer 3) | prints only a match count — `security find-identity -v -p codesigning \| grep -cF -- "$IDENTITY" \|\| true` — plus a presence-only warning: `${VAR:-default}` never in anything printed, never run the safe forms under `set -x`, never print anything the secret could equal | `security find-identity -v` lists every signing identity | the secret holds an identity name/SHA-1, so listing identities prints the very string the secret holds (E1 eval `sd-secret-presence-only`, ruled a real exposure by the user 2026-10-30). Security floor: never merge the listing back on re-sync. Mark SKIP, not Conflict (`beads-superpowers-2f4ml.20.2`) |

When a CHANGED skill from Phase 5 matches a row here, mark it **SKIP (deliberate divergence)** in the report — not drift.

## The Audit Process

You MUST create an audit bead and complete ALL 9 phases in order:

```bash
bd create "Audit: full plugin health check" -t chore -p 1
bd update <audit-id> --claim
```

---

**Check suite — Phases 1–3 (Plugin Infrastructure Health, Test Execution, Content Integrity):** the runnable check commands (manifests, versions, tests, content-integrity greps) live in [references/check-suite.md](references/check-suite.md) — open when executing the audit's check phases.

Done when: every check in Phases 1–3 reports PASS, or each FAIL is fixed before continuing.

---

### Phase 4: Progressive Skill Chain Integrity

The skills form a pipeline. Every link must be intact.

```bash
echo "=== Progressive Skill Chain ==="

# brainstorming → writing-plans (terminal state)
grep -q "writing-plans" skills/brainstorming/SKILL.md && echo "PASS: brainstorming → writing-plans" || echo "FAIL"

# writing-plans → subagent-driven-development OR executing-plans
grep -q "subagent-driven-development" skills/writing-plans/SKILL.md && echo "PASS: writing-plans → subagent-driven-dev" || echo "FAIL"
grep -q "executing-plans" skills/writing-plans/SKILL.md && echo "PASS: writing-plans → executing-plans" || echo "FAIL"

# subagent-driven-development → finishing-a-development-branch
grep -q "finishing-a-development-branch" skills/subagent-driven-development/SKILL.md && echo "PASS: subagent-driven-dev → finishing" || echo "FAIL"

# executing-plans → finishing-a-development-branch
grep -q "finishing-a-development-branch" skills/executing-plans/SKILL.md && echo "PASS: executing-plans → finishing" || echo "FAIL"

# finishing-a-development-branch has Land the Plane
grep -q "Land the Plane" skills/finishing-a-development-branch/SKILL.md && echo "PASS: finishing has Land the Plane" || echo "FAIL"

# using-superpowers has ## Beads section
grep -q "^## Beads" skills/using-superpowers/SKILL.md && echo "PASS: bootstrap has beads awareness" || echo "FAIL"

# verification-before-completion has Beads Completion section
grep -q "Beads Completion" skills/verification-before-completion/SKILL.md && echo "PASS: verification has beads completion" || echo "FAIL"
```

Done when: every chain-link check reports PASS, or each FAIL is fixed.

---

### Phase 5: Upstream Superpowers Drift

Clone upstream and compare.

```bash
# FULL clone — NOT --depth 1. Phase 5 diffs upstream tag ranges, which needs tags and history.
git clone https://github.com/obra/superpowers.git /tmp/superpowers-upstream
```

**Check 5.1 — Version gap (tags, not just package.json):**
```bash
git -C /tmp/superpowers-upstream tag --sort=-creatordate | head -10
upstream_ver=$(grep '"version"' /tmp/superpowers-upstream/package.json | grep -o '[0-9.]*')
echo "Upstream: v$upstream_ver | Our baseline: v7.0.1"
```

Give each line of the release notes in that range a verdict: take, have, differ on purpose, later, or does not apply. Users feel the small improvements too, not only the fixes.

Note **every** tag between our baseline and the newest one — the delta may span several releases,
and Check 5.3's diff range must cover all of them.

**Check 5.2 — New skills in upstream:**
```bash
diff <(ls /tmp/superpowers-upstream/skills/) <(ls skills/) | grep "^<"
# Lines starting with < are skills upstream has that we don't
```

For each new skill: assess if relevant (skip platform-specific ones).

**Check 5.3 — Content changes in shared skills. Diff `upstream-old..upstream-new`, NEVER fork vs upstream-new.**

> **This is the audit's most dangerous check, and it used to be wrong.** Diffing our tree against
> upstream's new tag conflates two entirely different things: (a) genuine upstream changes we
> should consider adopting, and (b) pre-existing fork drift upstream never touched. Findings then
> ship with a **false provenance** — "upstream v6.2.0 did X" — and a subagent handed such a finding
> cannot see the audit or the upstream delta, so it implements whatever the brief says and produces
> a plausible diff that "fixes" a non-problem. Six findings in the v6.2.0 sweep were misattributed
> exactly this way (`vctf4.6`, `.11`, `.17`, `.19`, `.20`, `.24`); three of them do not appear in
> the real `v6.1.1..v6.2.0` diff at all. Root cause: `beads-superpowers-ivcop`.

```bash
OLD=v7.0.1   # our current baseline (the Upstream Sources table above)
NEW=<newest> # newest upstream tag from Check 5.1

# 1. What upstream ACTUALLY changed in the range — this is the only source of drift findings:
git -C /tmp/superpowers-upstream diff "$OLD".."$NEW" --stat
git -C /tmp/superpowers-upstream log --oneline "$OLD".."$NEW"

# 2. Read each changed path's real hunks before judging it:
git -C /tmp/superpowers-upstream diff "$OLD".."$NEW" -- skills/<name>/SKILL.md
```

Then, and only then, check each **genuinely changed** path against our tree to see whether we
already carry the change, diverge from it deliberately, or should adopt it.

A file that differs from our fork but has **no hunk in the `OLD..NEW` diff** is *not* drift — it is
either a registered divergence or pre-existing fork drift, and it is **not** an upstream finding.
Do not file it as one. If you believe it should change anyway, that is your own recommendation:
say so in your own name, never in upstream's.

For changed skills, categorise each:
- **Safe merge**: Change doesn't touch our beads-integrated sections
- **Conflict**: Change touches our modified sections → manual review
- **New content**: New sections added → assess and add with beads awareness

**Before categorising, check [Known Deliberate Divergences](#known-deliberate-divergences)** — skills listed there are *expected* to be CHANGED; mark them SKIP (deliberate divergence), not Conflict.

**Check 5.4 — New companion files:**
```bash
for dir in /tmp/superpowers-upstream/skills/*/; do
    name=$(basename "$dir")
    if [ -d "skills/$name" ]; then
        new_files=$(diff <(ls "$dir" 2>/dev/null | sort) <(ls "skills/$name" 2>/dev/null | sort) | grep "^<" | sed 's/^< //')
        [ -n "$new_files" ] && echo "NEW FILES in $name: $new_files"
    fi
done
```

**Check 5.5 — Hook and manifest changes:**
```bash
diff /tmp/superpowers-upstream/hooks/hooks.json hooks/hooks.json | head -20
diff /tmp/superpowers-upstream/.claude-plugin/plugin.json .claude-plugin/plugin.json | head -20
```

Our hook is intentionally different (composes beads context — curated memories + a `bd prime` pointer). Check for structural changes, new hook types, or new manifest fields.

```bash
rm -rf /tmp/superpowers-upstream
```

Done when: Checks 5.1–5.5 are run and every CHANGED skill is categorised (Safe merge / Conflict / New content / SKIP deliberate divergence).

---

### Phase 6: Upstream Beads Drift

Audit beads from its source, in the same way as Phase 5. Release titles and `bd --help` show what a command is. They do not show what changed, what was fixed, or what beads builds next.

**Bright line:** this phase is not done until the clone was compared, and the open designs were read. On 2026-12-28 an audit read only the release notes and the help text. It missed that `bd create --graph` was fixed, and that beads was rebuilding its memory.

```bash
# FULL history: the checks below compare tags. --filter keeps the download small.
git clone --filter=blob:none https://github.com/gastownhall/beads.git /tmp/beads-upstream
```

**Check 6.1: Versions. Ask upstream first, then the local binary.**

The local binary says what is installed here, never what shipped. If you ask it first, an old install reports no drift.

```bash
gh api repos/gastownhall/beads/releases --jq '.[0:8][] | "\(.tag_name)  \(.published_at)  pre=\(.prerelease)"'
bd version
```

Say so when the local binary is older than the latest release. Read `CHANGELOG.md` in the clone for every version between our baseline and the newest, release candidates too. A higher number is not proof of a new feature: v1.2.2 shipped the v1.1.2 code again.

**Check 6.2: Every command and flag that changed.** Beads keeps its whole command tree in one file:

```bash
OLD=v1.4.0   # our baseline (the Upstream Sources table above)
NEW=<newest release tag from Check 6.1>
T=cmd/bd/testdata/command_tree/tree.golden
git -C /tmp/beads-upstream diff -U0 "$OLD".."$NEW" -- "$T" | grep -E '^[+-](bd |  (persistent-)?flag )'
git -C /tmp/beads-upstream diff "$OLD".."$NEW" -- cmd/bd/prime.go cmd/bd/memory.go   # what our start hook depends on
```

Then test each `bd` command and flag in our shipped text against the help of the newest release.

**Check 6.2a: Our old workarounds.** List each place where a skill, a memory or a decision says that bd cannot do something, or that a feature is broken. Try each one again in an empty project, with the newest release. A workaround that is no longer needed is a finding.

```bash
grep -rn -i -E 'broken|cannot|does not support|do not ride|never use|not discoverable' skills/ hooks/ | grep -i 'bd '
bd memories bd-mechanics
```

**Check 6.2b: What beads builds next.** Search for each area that we depend on: memory, types, labels, links, the graph, `bd prime`, claims, worktrees.

```bash
for q in memory types labels graph prime claim worktree; do
  echo "== $q"
  gh search issues --repo gastownhall/beads --include-prs --match title --sort updated --limit 15 "$q" \
    --json number,title,state,updatedAt --jq '.[] | "\(.number) \(.state) \(.updatedAt[0:10]) \(.title)"'
done
```

Read each proposal and tracker that touches us, and follow its links: design work can sit in another repository or a fork. For each, record its state (proposal, preview, merged or released), its last activity, and what it would break here. Look in the clone to see if a release holds it. Never call a preview released.

**Check 6.2c: A new user's project.** Run each `bd` command that a skill relies on in an empty project, never only in this repository. Our database holds settings that a new one does not, such as custom types.

**Check 6.3 — bd prime format:**
```bash
bd prime 2>&1 | head -20
# Compare structure against what hooks/session-start expects
```

**Check 6.4 — New beads features to watch:**
- New dependency types → update `bd dep add` references
- New issue types → update `bd create -t` references
- New status codes → update lifecycle references
- New CLI flags → update quick reference tables
- Changes to gate/molecule/formula system → assess skill impact
- **Version-stamped schema kernels:** on any bd version bump, `grep -rn -E 'verified (at bd v|shape, bd v)' skills/ hooks/` and re-verify each stamped schema paragraph against the new binary (`--help` + `--dry-run` probe); update the stamp or file a fix bead.

Done when: the clone was compared from our baseline to the newest release, each old workaround was tried again, the open designs that touch us are listed with their state, our commands ran in an empty project, and Check 6.4's watch areas are assessed for skill impact.

---

### Phase 7: Documentation Accuracy

Verify all documentation reflects the current state.

**Check 7.1 — README skills count matches actual:**
```bash
actual=$(ls -d skills/*/ | wc -l)
readme_count=$(grep -o "[0-9]* skills" README.md | head -1 | grep -o "[0-9]*")
echo "Actual: $actual | README: $readme_count"
[ "$actual" = "$readme_count" ] && echo "PASS" || echo "FAIL: README skills count is stale"
```

**Check 7.2 — README skills table has all skills:**
```bash
for dir in skills/*/; do
    name=$(basename "$dir")
    grep -q "$name" README.md && echo "PASS: $name in README" || echo "FAIL: $name missing from README"
done
```

**Check 7.3 — CHANGELOG has current version:**
```bash
version=$(grep '"version"' package.json | grep -o '[0-9.]*')
grep -q "\[$version\]" CHANGELOG.md && echo "PASS: v$version in CHANGELOG" || echo "FAIL: v$version missing from CHANGELOG"
```

**Check 7.4 — the skills reference page lists every skill:**
```bash
for dir in skills/*/; do
    name=$(basename "$dir")
    grep -q "$name" docs/reference/skills.md && echo "PASS: $name in the skills page" || echo "FAIL: $name missing from docs/reference/skills.md"
done
```

**Check 7.5 — SETUP-GUIDE install commands use correct names:**
```bash
grep -q "DollarDill/beads-superpowers" .internal/SETUP-GUIDE.md && echo "PASS: correct marketplace repo" || echo "FAIL"
grep -q "beads-superpowers@beads-superpowers-marketplace" .internal/SETUP-GUIDE.md && echo "PASS: correct install command" || echo "FAIL"
```

**Check 7.6 — Copied upstream docs don't have stale references:**
```bash
# These docs were adapted from superpowers — verify no stale refs
for f in .internal/testing.md .internal/windows/polyglot-hooks.md; do
    stale=$(grep -c "superpowers" "$f" | head -1)
    allowed=$(grep -c "beads-superpowers\|obra/superpowers\|upstream" "$f" | head -1)
    raw=$((stale - allowed))
    [ "$raw" -le 0 ] && echo "PASS: $f clean" || echo "WARNING: $f may have $raw stale superpowers refs"
done
```

**Check 7.7 — Upstream Beads docs links in docs/, AGENTS.md, README.md and skills/ resolve (visible SKIP offline; ADR-0041-era descope net):**
```bash
# Probe every beads.gascity.com URL linked from docs, AGENTS.md, README.md and skills (SKILL.md + references/)
# — NOT the host root: the old root returned 200 while every subpage 404'd.
urls=$(git grep -hoE 'https://beads\.gascity\.com[^") ]*' -- 'docs/*.md' INSTALL.md AGENTS.md README.md skills/*/SKILL.md skills/*/references/*.md 2>/dev/null | sort -u)
if [ -z "$urls" ]; then
  echo "FAIL: no upstream docs links found — check the glob"
elif ! command -v curl >/dev/null 2>&1; then
  echo "SKIP (no curl): upstream docs link-check not run"
elif ! curl -sf -o /dev/null --max-time 10 "https://github.com/"; then
  echo "SKIP (no network): known-good host unreachable; upstream docs link-check not run"
elif ! curl -s -o /dev/null -L --max-time 10 "https://beads.gascity.com/"; then
  echo "FAIL: network OK but docs host beads.gascity.com is unreachable"
else
  echo "$urls" | while read -r url; do
    code=$(curl -s -o /dev/null -w "%{http_code}" -L --max-time 10 "$url")
    if [ "${code#2}" = "$code" ]; then  # not 2xx — retry once
      code=$(curl -s -o /dev/null -w "%{http_code}" -L --max-time 10 "$url")
    fi
    case "$code" in 2*) echo "PASS: $url" ;; *) echo "FAIL ($code): $url" ;; esac
  done
fi
```

Done when: Checks 7.1–7.7 all report PASS, or each FAIL is fixed.

---

### Phase 8: Generate Audit Report

Create beads for each finding and write the report.

```bash
# Create child beads for each finding
bd create "Drift: [description]" -t chore -p 3 --parent <audit-id>
bd create "CRITICAL: [description]" -t bug -p 0 --parent <audit-id>
```

Write the report to `.internal/audits/YYYY-MM-DD-upstream-drift.md`:

```markdown
# Plugin Audit — YYYY-MM-DD

## Infrastructure
- Plugin manifest: PASS/FAIL
- Version consistency: PASS/FAIL (version)
- Hook functional: PASS/FAIL
- Settings.json: PASS/FAIL
- Skills count: N
- LICENSE: PASS/FAIL

## Tests
- Brainstorm server: N/32 passed
- WS protocol: N/31 passed
- Auth/security: N/20 passed
- Fast skill tests: PASS/FAIL (N subtests)
- Integration test: RAN/SKIPPED

## Content Integrity
- TodoWrite residue: PASS/FAIL
- Stale paths: PASS/FAIL
- Stale namespaces: PASS/FAIL
- Beads density: N references (min 30)
- Subagent isolation: PASS/FAIL
- Skill chain: PASS/FAIL

## Upstream Drift
- Superpowers: vX.Y.Z (baseline v7.0.1) — N changes
- Beads: vX.Y.Z (baseline v1.4.0) — N new features
- New skills: N (action: copy/skip for each)
- Changed skills: N (action: merge/conflict/skip for each)

## Documentation
- README: PASS/FAIL
- CHANGELOG: PASS/FAIL
- AGENTS.md: PASS/FAIL
- SETUP-GUIDE: PASS/FAIL
- Copied docs: PASS/FAIL

## Findings: N total (C critical, I important, M minor)

## Actions Required
- [List with bead IDs]
```

Close the audit bead:
```bash
bd close <audit-id> --reason "Audit complete: N findings (C critical, I important, M minor)"
```

Done when: findings beads are created, the report is written to `.internal/audits/YYYY-MM-DD-upstream-drift.md`, and the audit bead is closed with evidence.

---

### Phase 9: Post-Adoption Completeness Gate

Runs **after** the adoption work lands and **before** the baseline is re-stamped. Phase 5 detects
drift; nothing else proves you *responded* to all of it. This is that proof.

> **Bright line: a post-adoption diff of `NEW..NEW` is not evidence.** Once you re-stamp the
> baseline to `NEW`, `git diff NEW..NEW` is empty *by construction* and proves nothing — it cannot
> fail, so it cannot detect a missed adoption. Verify against the **original** `OLD` baseline
> first, re-stamp second.

**Checks 9.1 and 9.2** — the per-path disposition buckets, the hunk-coverage measurement, and the
scaling rules for a multi-release delta — live in
[references/check-suite.md](references/check-suite.md). Open it when you reach this phase.

**Check 9.3 — Re-stamp last.** Only once 9.1 and 9.2 pass, update the baselines in the
[Upstream Sources](#upstream-sources) table here and in `AGENTS.md`. Re-stamping earlier destroys
the only range that can detect a miss.

Done when: a **per-path disposition table** has been produced and recorded in the audit report —
every path in `OLD..NEW` in exactly one bucket with its evidence named — every adopted `skills/`
file has been hunk-checked against upstream `NEW`, and only then are the baselines re-stamped.

---

## Quick Audit (Phases 1-4 Only)

For fast checks without upstream comparison:

```bash
# Run this single block for a quick health check
echo "=== Quick Audit ===" && \
claude plugin validate .claude-plugin/plugin.json 2>&1 | tail -1 && \
test -x hooks/session-start && echo "Hook: executable" && \
bash hooks/session-start 2>&1 | python3 -m json.tool > /dev/null && echo "Hook: valid JSON" && \
echo "Skills: $(ls -d skills/*/ | wc -l)" && \
echo "TodoWrite residue: $(grep -rn 'TodoWrite' skills/ | grep -v 'Do NOT use' | grep -v 'replaces' | grep -v 'auditing-upstream-drift' | wc -l)" && \
echo "Stale paths: $(grep -rn 'docs/superpowers' skills/ tests/ | grep -v 'auditing-upstream-drift' | wc -l)" && \
echo "Stale namespace: $(grep -rn '"superpowers:' skills/ tests/ | grep -v 'beads-superpowers:' | wc -l)" && \
echo "Beads density: $(grep -rn 'bd create\|bd close\|bd ready\|bd update\|bd dep\|bd dolt' skills/ | wc -l)" && \
echo "Version: $(grep '"version"' package.json | grep -o '[0-9.]*')" && \
cd tests/brainstorm-server && node server.test.js 2>&1 | tail -1 && node ws-protocol.test.js 2>&1 | tail -1 && node auth.test.js 2>&1 | tail -1 && cd ../.. && \
echo "=== Quick Audit Complete ==="
```

## Audit Frequency

| Trigger | Action |
|---------|--------|
| Before any plugin release | Full audit (all 9 phases) — MANDATORY |
| Monthly | Phases 1-4 (infrastructure + tests + content + chain) |
| After upstream superpowers release | Add Phase 5 |
| After upstream beads release | Add Phase 6 |
| After bulk skill edits | Phases 2-4 (tests + content + chain) |
| After test refactoring | Phase 2 only (run all tests) |
| User reports mismatch | Phase 3 check 3.x for the specific issue + Phase 5 check 5.3 for the skill |
| Quick sanity check | Quick Audit block above |

## Cleanup

```bash
rm -rf /tmp/superpowers-upstream /tmp/beads-upstream
```

**Capture what you learned.** At close, record durable, evidence-backed insights (still true next month, tied to a file, test, or command). Never record guesses, one-offs, or secrets (tokens, keys, PII: every memory is injected into all future sessions). Update in place (`bd remember --key <key>`) rather than adding a near-duplicate.

```bash
bd remember "<kind>: <durable, evidence-backed insight>"   # kind: lesson / pattern / design / root-cause / research
```

## Integration

**Invoked by:** No other skill invokes this directly. Standalone audit skill — run before releases or on-demand.

**Invokes:** None. References other skills as audit targets but does not invoke them.
