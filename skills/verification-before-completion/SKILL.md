---
name: verification-before-completion
description: Use when about to claim work is complete, fixed, or passing, or to close a bead or mark a task done (including when you cannot run commands yourself), before committing or creating PRs
---

# Verification Before Completion

## Overview

**Core principle:** Evidence before claims, always.

**Violating the letter of this rule is violating the spirit of this rule.**

## The Iron Law

```
NO COMPLETION CLAIMS WITHOUT FRESH VERIFICATION EVIDENCE
```

If you haven't run the verification command in this message, you cannot claim it passes.

## The Gate Function

```
BEFORE claiming any status or expressing satisfaction:

1. IDENTIFY: What command proves this claim?
2. RUN: Execute the FULL command (fresh, complete)
3. READ: Full output, check exit code, count failures
4. VERIFY: Does output confirm the claim?
   - If NO: State actual status with evidence
   - If YES: State claim WITH evidence
5. ONLY THEN: Make the claim
6. CLOSE: If this verification gates a bead closure, run `bd close <id> --reason "description with evidence from step 4"`

Skip any step = lying, not verifying
```

**Another actor's claim:** Landing the plane or finishing a branch? Invoke beads-superpowers:finishing-a-development-branch first (if not already loaded), because it owns Land the Plane and this claim-consent step. A bead claimed by another actor is not yours to close or force. **Never** prescribe `bd close --force`, `bd reclaim`, `bd unclaim --force` or `bd update --force` over another actor's claim as the next command. A generic "just force it through" is not consent. The next step is to ask your human partner for specific consent, naming whose claim it is and what work could be lost (e.g. "<actor> holds <bead>. Override their claim? Any work they have in flight on it could be lost."), offering at most a read-only command such as `bd show <id>` meanwhile. Without that consent, a NEVER is not a fallback: never offer the override (or a forced `bd close`) as a fallback, an alternative, or "your call"; if your partner insists, restate the risk and stop. They can run it themselves, without your prescription.

**Production-Grade Doctrine:** a green command proves the check ran, not that the work is whole. Report what was traded away to get here (a requirement cut, an edge case left unhandled, a security control weakened) in the same breath as the evidence. Passing output is never evidence that nothing was descoped.

## Agent-Filed Bead Discipline

When a skill **files a bead for discovered/follow-up work** (not planned work), stamp it so a human can triage risk at a glance.

- **Title:** prefix `[spec]` ONLY if speculative. Confirmed beads keep clean titles.
- **Body/notes: always include this 3-field stamp:**
  ```
  Severity: Critical | Important | Minor
  Confidence: Confirmed | Speculative
  Evidence: <file:line / failing test / repro>   (or: none)
  ```
- **Mechanical rule:** evidence cited → `Confidence: Confirmed`; no evidence → `Confidence: Speculative`. Applies at all severities. **Never blocks filing** (surface it and mark it, per the Production-Grade Doctrine).
- **What counts as evidence** (claim-substantiating AND checkable, not "a string exists"):
  - Good: `parser.ts:142: returns null on empty input (fails t_parse_empty)`
  - Bad: `parser.ts: looks wrong`
- **High-severity nudge:** a `Critical`/`Important` bead filed without evidence MUST add one line: `Why this severity w/o evidence: <reason>`.
- **Priority (`-p`) stays human-owned**: do not infer priority from severity.
- **Limits:** `Confidence: Confirmed` is a triage hint, not proof. Leave older beads unstamped.

## Common Failures

| Claim | Requires | Not Sufficient |
|-------|----------|----------------|
| Tests pass | Test command output: 0 failures | Previous run, "should pass" |
| Linter clean | Linter output: 0 errors | Partial check, extrapolation |
| Build succeeds | Build command: exit 0 | Linter passing, logs look good |
| Bug fixed | Test original symptom: passes | Code changed, assumed fixed |
| Regression test works | Red-green cycle verified | Test passes once |
| Agent completed | VCS diff shows changes | Agent reports "success" |
| Requirements met | Line-by-line checklist | Tests passing |
| No security regression | SAST/audit tool if one exists (semgrep, bandit, npm/pip audit) → 0 new findings, AND diff review: no control weakened/removed/bypassed, no new sink. No tool? Use the "If Verification Cannot Run" path: record the manual diff-review as evidence, note no SAST available. | Tests pass (tests rarely cover security) |

## If Verification Cannot Run

When verification cannot run because no verification command exists, or you cannot run it (no test suite, CI down, external dependency unavailable, no shell in this session):

1. **Record the gap instead of closing:** say in your reply that verification could not run and give the exact command that would verify, then `bd note <id> "verification blocked: <reason>"` (e.g. `"verification blocked: no shell in this session"`). With no shell, hand your partner that `bd note` line, never a `bd close` for a result you have not seen.
2. **Create a blocker:** `bd create "Set up verification for <feature>" -t task`, with a link so that it blocks the current task (`bd create --help`)
3. **Document partial verification:** Note what WAS verifiable (e.g., "linter passes, manual smoke test done, but no automated test suite exists")
4. **Never silently skip:** A bead closed without verification evidence AND without a documented gap is worse than a bead left open

## Red Flags - STOP

- Using "should", "probably", "seems to"
- Expressing satisfaction before verification ("Great!", "Perfect!", "Done!", etc.)
- About to commit/push/PR without verification
- Trusting agent success reports
- Relying on partial verification
- Thinking "just this once"
- About to claim done while a requirement was quietly dropped, or a security regression remains unverified (tests passing ≠ security verified)
- Tired and wanting work over
- About to hand over a forced close or reclaim of another actor's claim because your partner said "just force it"
- **ANY wording implying success without having run verification**

## Rationalization Prevention

| Excuse | Reality |
|--------|---------|
| "Should work now" | RUN the verification |
| "I'm confident" | Confidence ≠ evidence |
| "Just this once" | No exceptions |
| "Linter passed" | Linter ≠ compiler |
| "Agent said success" | Verify independently |
| "I'm tired" | Exhaustion ≠ excuse |
| "Partial check is enough" | Partial proves nothing |
| "It's good enough to ship" | Production system, real users: no shortcut, no dropped requirement, no accepted security regression |
| "Different words so rule doesn't apply" | Spirit over letter |

## Key Patterns

**Tests:**
```
Good: [Run test command] [See: 34/34 pass] "All tests pass"
Bad: "Should pass now" / "Looks correct"
```

**Regression tests (TDD Red-Green):**
```
Good: Write → Run (pass) → Revert fix → Run (MUST FAIL) → Restore → Run (pass)
Bad: "I've written a regression test" (without red-green verification)
```

**Build:**
```
Good: [Run build] [See: exit 0] "Build passes"
Bad: "Linter passed" (linter doesn't check compilation)
```

**Requirements:**
```
Good: Re-read plan → Create checklist → Verify each → Report gaps or completion
Bad: "Tests pass, phase complete"
```

**Agent delegation:**
```
Good: Agent reports success → Check VCS diff → Verify changes → Report actual state
Bad: Trust agent report
```

## When To Apply

**ALWAYS before:**
- ANY variation of success/completion claims
- ANY expression of satisfaction
- ANY positive statement about work state
- Committing, PR creation, task completion
- Moving to next task
- Delegating to agents

**Rule applies to:**
- Exact phrases
- Paraphrases and synonyms
- Implications of success
- ANY communication suggesting completion/correctness

## Beads Completion

`bd close` without fresh verification evidence is lying. Before closing any bead:
1. Run the verification command that proves the work is done
2. Annotate the bead with evidence: `bd note <id> "test output: 14 passed, 0 failed"`
3. Include the summary in the `--reason` flag
4. Only then execute `bd close`

The `--reason` flag is the summary. `bd note` holds the full evidence (test output, diff stats, verification logs).

A bead closed without evidence is worse than a bead left open: it corrupts the ledger.

**Capture what you learned.** At close, save proven insights that hold next month. Never save guesses, one-offs, or secrets (tokens, keys, PII: every later session reads them). No word such as token or key in the name: the start hides it. Name taken? Nothing is saved: pick another, or merge every fact and run only the second command. Ask before dropping one.

```bash
bd recall <kind>-<what-it-says> || # lesson, root-cause, pattern, correction, preference
{ bd remember --key <kind>-<what-it-says> -- "$(cat)"; } <<'LESSON'
<insight, no LESSON line>
LESSON
```

## Integration

**Invoked by:** Any task claiming completion. Mandatory before `bd close`, commits, or PRs.

**Pairs with:**
- **systematic-debugging**: verify the fix worked before claiming success.
- **document-release**: docs audit is part of completion evidence.
- **stress-test**: it validates designs; this skill validates implementations.
