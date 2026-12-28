# After the Design

Read this when your partner has approved the design of a project and you are about to write the spec.

## Write the spec

**Documentation:**

- Write the validated design (spec) to `.internal/specs/YYYY-MM-DD-<topic>-design.md`
  - (User preferences for spec location override this default)
- Write a plain document that a talented builder in the domain could plan from without going back to your partner. Cover the intent and the why; goals, non-goals and anti-goals; constraints; the two or three approaches, what each trades off, the one they picked and why; the parts of the how that they decided; and what is left to the builder. Cover the parts and how they connect, the data flow, error handling, security, and testing
- Commit the design document by its path, so that nothing else already staged goes in with it: `git add -- "<path>" && git commit -m "<message>" -- "<path>"`
- Work that is not software has no fixed place: pick a sensible one and say where
- List every choice you made yourself (a delegated default, a minor builder-check item) in the spec as "my call", never as agreed.

## Builder check

Before the spec-review gate, every time, dispatch a fresh general-purpose subagent with `builder-check-prompt.md` (in this skill's directory, beside `SKILL.md`). Fill in only the domain and the spec path. Wait for it to come back before you open the gate. It runs even when your partner may pick stress-test at the gate: the builder check catches gaps, stress-test interrogates decisions.

Sort what comes back:

- **Already answered** by the conversation or the project → write the answer into the spec.
- **Minor** (a sensible builder could settle it without changing what gets built) → decide it and mark it "my call" in the spec.
- **The partner's to decide** (only your partner can answer it, and the answer changes what gets built) → ask in one batched round, most important first, at most the top 5. Then update the spec with the answers.

Partner's items ranked below the top 5 that the spec does not answer: decide them yourself and list them in the spec as "my call". A security trade-off is never ranked out or decided as "my call": it always joins the batch and does not count toward the top 5. A Minor security item still gets a secure default, never an insecure one. One round only: the check never produces a second round of questions. Commit the updated spec before the gate.

"nothing important left" is an acceptable result. The builder check is not a guarantee: the spec-review gate and its stress-test option remain the backstop.

Without a subagent tool, read the spec as that builder yourself, with the same prompt. A spike or a small change never gets a builder check.

## Spec-review gate

**User Review Gate:**
After the builder check, **open the spec file in the user's editor** so they can review it, then gate progression with your structured question tool (content below; shape shown in Claude Code schema, adapt it to your tool):

**User's preferred editor:** [run this first, exactly as written, and use its output: `echo ${VISUAL:-${EDITOR:-not-configured}}`]

**Run the open command as a standalone Bash call.** Never chain it after `bd` commands in the same invocation (e.g., `bd close <id> && open file.md`). The combination hangs.

```bash
# Open in user's preferred editor, with platform fallbacks
if [ -n "$VISUAL" ]; then
  "$VISUAL" "<spec-file-path>"
elif [ -n "$EDITOR" ]; then
  "$EDITOR" "<spec-file-path>"
elif command -v open >/dev/null 2>&1; then
  open "<spec-file-path>"
else
  xdg-open "<spec-file-path>" 2>/dev/null
fi
# If none available: just report the path
```

Then immediately ask via your structured question tool (content below; shape shown in Claude Code schema, adapt it to your tool):

<!-- Canonical 3-option stress-test gate: keep identical to writing-plans/SKILL.md -->

```json
{
  "questions": [{
    "question": "Spec opened in your editor at `<path>`. Review it and let me know how to proceed.",
    "header": "Spec review",
    "options": [
      {"label": "Approved + stress-test (Recommended)", "description": "Spec looks good. Run an adversarial stress-test before writing the plan"},
      {"label": "Approved", "description": "Spec looks good. Skip stress-test and proceed to writing the implementation plan"},
      {"label": "Needs changes", "description": "I want to revise the spec before proceeding"}
    ],
    "multiSelect": false
  }]
}
```

Route on the answer:
- **Approved + stress-test** → invoke the `stress-test` skill with the spec path (`.internal/specs/YYYY-MM-DD-<topic>-design.md`) as the Mode-A artifact; when it completes, invoke `writing-plans`.
- **Approved** → invoke `writing-plans` directly.
- **Needs changes** → make the requested changes and present this gate again. Only proceed once approved.

## Hand-off to writing-plans

**Implementation:**

- The stress-test offer is in the spec-review gate above (the "Approved + stress-test" option). There is no separate stress-test prompt.
- Invoke the writing-plans skill to create a detailed implementation plan (after stress-test, if selected).
- Do NOT invoke any other skill besides stress-test (offered at the gate) and writing-plans.
- Pass the brainstorming bead context forward: the epic bead created during plan execution should reference the brainstorming session bead via `bd dep add <epic-id> <brainstorming-bead-id> --type discovered-from`
