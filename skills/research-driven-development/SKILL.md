---
name: research-driven-development
description: Use when the user asks a question about a topic, requests research, or when understanding something is needed before planning. Triggers on "research this", "what is X", "how does Y work", "compare A vs B", "investigate", "deep dive", "look into".
---

# Research-Driven Development

Dispatch parallel research agents, synthesize their findings, and write a persistent research document. Research is complete only when that document exists.

**Announce at start:** "I'm using the research-driven-development skill to investigate this topic."

## When to Use

- User asks a question about a technology, concept, or approach
- User says "research this", "deep dive", "investigate", "look into"
- User asks "what is X", "how does Y work", "compare A vs B"
- Before planning a non-trivial task that requires understanding first
- When you need to understand something before making a decision

## When NOT to Use

When one of these holds, answer directly: don't announce this skill or explain why it doesn't apply.

- User asks about a specific file in the current codebase (just read it)
- The answer is a single fact you already know with certainty
- User explicitly asks for a quick verbal answer

## Iron Law

> **NO RESEARCH WITHOUT A DOCUMENT.**
> Every research task produces a written artifact. Verbal answers without persistent documents are prohibited. If you researched it, write it down.

## Grounding Rule

> **Every load-bearing claim must be grounded by the verify stage (Step 4) before the document is written.**

## Pipeline

```
Step 0: Scope check (conditional)
Step 1: Create bead + calibrate effort
Step 2: Check existing knowledge
Step 3: Decompose + dispatch parallel research agents
Step 4: Synthesize + verify findings
Step 4.5: Gap-closing round (if needed)
Step 5: Write document
Step 6: End-gate (top-level only) + close bead
```

## Step 0: Scope Check (conditional)

If the question is already specific, **skip this step**. Run it **only when you cannot name the sources you'd search or the decision the answer informs**, as in "research databases" (too vague). Do NOT run it when scope is already present, as in "compare Postgres vs SQLite for our embedded Dolt use case". It clears up an unclear question and is not a quality gate. The "When NOT to Use" list still applies.

When it runs, ask 2–3 clarifying questions via your structured question tool (scope, use case, the decision it informs). Add the answers to the research question before Step 1.

## Step 1: Create a Bead + Calibrate Effort

```bash
bd create "Research: <topic>" -t task -p 2
bd update <id> --claim
```

**Calibrate effort. The query tier sets the agent count:**

| Tier | When | Agents | Searches |
|------|------|--------|----------|
| Simple fact-finding | one factual answer | 0–1 (no decomposition) | ~3–10 |
| Comparison / decision | weigh 2+ options | 2–4 sub-questions, one agent each | ~10–15 each |
| Complex / open-ended | broad or architectural | up to 10 sub-questions | as needed |

**Hard ceiling: at most 10 parallel agents per round.** `@explore` (Step 3), when dispatched, counts as one of the 10. Verifiers (Step 4) and gap-closing rounds (Step 4.5) have their own budget, outside this cap. The harness runs about min(16, cores−2) agents at once and queues the rest, so 10 per round does not mean 10 at the same time. Scale effort to the question. Do not over-dispatch.

## Step 2: Check Existing Knowledge

Before launching new research, search for existing coverage:

```bash
# Check beads memories for prior context
bd memories <keyword>

# Query the knowledge-beads, the main index for deduplication (reference-class
# research lives here as deferred `research`-labeled beads, not in the old
# kv store or as a doc-grep)
bd list --label <topic> --status all
bd search "<keywords>" --status all
```

Read the hits before you decide: `bd list --label <topic> --status all --flat --long -n 10` prints bodies inline (more than 10 hits: narrow the query, never triage truncated titles). The hits are pointers, not knowledge. Conclude that "comprehensive coverage already exists" only after you read the hit bodies, never from titles alone.

Same lookup researchers run; see the "Search the knowledge base first" step in `./researcher-prompt.md`.

**If comprehensive coverage already exists:** Reference it, add any new findings as updates, and close the bead. Do not duplicate existing research.

## Step 3: Decompose + Dispatch Parallel Research Agents

**Decompose first** (skip for the Simple tier): break the topic into **3–6 complementary sub-questions** (for opinion/design topics, 2–3 perspectives) that collectively cover it. Assign **one researcher agent per sub-question**. Never hand every agent the raw topic. Launch all agents in a **single message with multiple `Agent` tool calls** so they run concurrently. **Cap: 10 parallel agents (Step 1).**

### The delegation contract (every dispatch)

Each agent's brief MUST state all four parts, because vague briefs cause duplicated and missed work:

1. **Objective:** the specific sub-question, not the whole topic.
2. **Output format:** structured findings, and a **verbatim supporting quote for every load-bearing claim** (the grounding verifier re-fetches independently; this quote is only the fallback if that re-fetch is inconclusive).
3. **Tools / sources:** which to prefer (official docs over blogs).
4. **Boundaries:** what this agent owns vs. its neighbours, so sub-questions don't overlap.

Add to every brief: **start wide, then narrow.** Open with a SHORT broad query and see what's available before you narrow. Never lead with a long, hyper-specific query.

### Agent A: Researchers (web + documentation)

Dispatch via the `Agent` tool:

1. `Read` the prompt template at `./researcher-prompt.md`
2. Use its content as the `prompt` parameter, appending the sub-question + the four contract parts above + bead context (bead ID, what decision this informs, prior knowledge from `bd memories`)
3. Use `subagent_type: "general-purpose"` (do NOT use `"researcher"`, because that built-in agent's system prompt overrides the template)

### Agent B: @explore (codebase), one agent, conditional

Dispatch **exactly one** `@explore` agent (`subagent_type: "Explore"`) **only when the topic has codebase relevance** ("how does X work *here*", "should we adopt Y"). It counts as one of the 10 and is **not decomposed** (it's already a broad codebase sweep), but gets the same 4-part contract:

> Objective: find existing implementations, patterns, config, tests, and docs related to [topic] in this repo. Output: what exists, where (`file:line`), and how it relates. Boundaries: codebase only, no web. Report concisely.

**Pure codebase question**: dispatch only `@explore`.

## Step 4: Synthesize + Verify Findings

After the agents return, you synthesize.

1. **Merge findings:** combine the sub-question results + codebase findings; merge semantic duplicates.
2. **Verify grounding (dispatch the 3-layer stage below):** every load-bearing claim must clear layer 1 + layer 2 (escalating to layer 3 on doubt) before being kept. Tag each surviving load-bearing claim inline with its verified source (`[S1]`).
3. **Assign confidence per finding:** **high** (multiple primary sources agree) / **medium** (secondary or split) / **low** (single source / blog / contested), with a one-line rationale.
4. **Resolve contradictions, keep the verdict:** when sources conflict, determine which is authoritative and recommend. When the conflict is load-bearing, also record both positions in an optional **Disagreements** note. Never silently average, and never avoid the call.
5. **Identify gaps:** list load-bearing claims that rest on a single source or are unresolved (feeds Step 4.5).
6. **Extract actionable items:** note recommended beads.

### Grounding Verify Stage

The verifier checks **citation soundness, not truth**: does the cited source actually contain a span that entails this claim? It never judges whether the claim itself is true. This stage runs for **every tier, including Simple** (one cheap verifier is enough for a single-fact claim).

**Load-bearing heuristic:** a claim is load-bearing if a recommendation, decision, or comparison in the document rests on it. Non-load-bearing color/context claims are not verified.

Dedup semantically equivalent claims first, then verify the **top-K** load-bearing claims. If more exist, **log which were not independently verified** in a visible note. Never truncate silently.

**Layer 1: deterministic pre-filter (no LLM, always runs, all tiers)**
- Every load-bearing claim carries a source tag → else flag ungrounded.
- The cited URL resolves (HTTP check, e.g. `WebFetch` or a HEAD request) → else flag as a possibly-fabricated source.

**Layer 2: blinded verifier (fast/cheap model; entailment only; default 1 verifier per claim).** For each load-bearing claim that passed layer 1, dispatch one fresh-context verifier:
1. `Read` the prompt template at `./verifier-prompt.md`.
2. Fill in only the claim text and the cited URL. Name no author, and do not say that this is "our" research, because a verifier that knows favors its own side.
3. Dispatch via the `Agent` tool: `subagent_type: "general-purpose"`, using a fast/cheap model.
4. Collect its three-way verdict: `{ verdict: SUPPORTED | UNSUPPORTED | INCONCLUSIVE, supporting_span, confidence, reason }`.

**Layer 3: escalate on doubt (not always-on).** Accept a clean SUPPORTED verdict with a verbatim span immediately, with no escalation. **Only** on UNSUPPORTED / INCONCLUSIVE / low-confidence, escalate that single claim:
1. First to a **3-way fast/cheap-model ensemble** (majority verdict, same `./verifier-prompt.md` template).
2. If still split, to **one fresh blinded stronger-model verifier** (same template, same blinding and re-fetch contract). Its verdict is final. The check stays independent of the author model from end to end.

Verifiers and escalations are **excluded from the 10-cap**. Their own budget is ~1 verifier per load-bearing claim, and 3-way only when contested.

**Verdict handling:**
- **SUPPORTED** → keep the claim, tagged with its verified span/source.
- **UNSUPPORTED** → the source doesn't actually support the claim → feeds Step 4.5.
- **INCONCLUSIVE** → never drop the claim for a fetch failure. Retry once / follow one redirect / fall back to the researcher's original quote; if still unreadable, keep the claim but flag it "source unverifiable" with lowered confidence, and feed it to Step 4.5 for a better source.

## Step 4.5: Gap-Closing Round (if needed)

If Step 4 surfaced load-bearing claims resting on a single source, unresolved, or **UNSUPPORTED / unresolved-INCONCLUSIVE from the grounding verify stage**, **dispatch one narrow follow-up round of 1–2 targeted agents** aimed only at those gaps (not a second full fan-out) to find a legitimate supporting source, then re-synthesize and re-verify. **Cap: 1–2 rounds total.** Record each: `bd note <id> "reflection round N: chasing <gaps>"`. If a claim still can't be grounded after this round, **remove it from the findings and revise any recommendation resting on it**. Never leave it dangling. Record the drop in the document's Refuted / Discarded Claims section with the reason. If no gaps, skip.

## Step 5: Write the Document

Research documents are written to **`.internal/research/`**, the project-local, gitignored knowledge base. The path is not configurable.

Filename: `YYYY-MM-DD-<topic-slug>.md`

Write the document using the structure in **`./document-template.md`** (read it now).

### Create the Research Knowledge-Bead

Create the knowledge-bead as part of this step, the moment the document is written. Never defer it.

**Secret/PII scan first:** before creating the bead, scan the one-line summary and the doc path for secrets or PII (tokens, keys, credentials, personal data). If either looks like a secret, flag it and **skip bead creation**. Never write a secret/token/PII into a bead description or metadata: bead descriptions are queryable and ride Dolt history, which outlives `bd forget`.

```bash
printf '%s' "<distilled 0.5-2.5KB summary: what the research established, key evidence, verdicts>" | \
bd create "<one-line summary of the research>" -t research -l kb,<1-3 topic labels from scripts/kb-label-vocab.txt> \
  --defer 2099-01-01 --metadata "$(jq -nc --arg d "<docpath>" '{doc:$d}')" --body-file - --silent
```

The description carries the distilled findings, so that a reader can act on it without opening the doc.

Labels: `kb` plus 1–3 topics, each from the controlled vocabulary (`scripts/kb-label-vocab.txt`).

### Quality Checklist

Verify that your document passes these checks before you write it, and grade it against them again before you close (if any check fails then, run one Step 4.5 round):

- [ ] **Summary exists** and is 2-3 sentences (not a paragraph)
- [ ] **Every finding has evidence and citation soundness:** no unsourced claims, and each load-bearing claim's source actually supports it. The independent re-fetch in Step 4 confirms this (the Step 3 quote is only the fallback)
- [ ] **Factual accuracy:** claims match their sources
- [ ] **Sources section has 3+ entries** with URLs (not "various sources"), including ≥1 primary/official source for each load-bearing claim
- [ ] **Dates and versions noted** for time-sensitive information
- [ ] **Contradictions resolved:** if sources disagreed, which is right and why
- [ ] **Codebase context included:** what exists now, not just what the web says
- [ ] **Completeness:** every sub-question answered
- [ ] **Recommendations are actionable:** "do X" not "consider doing X"
- [ ] **Effort efficiency:** agent count matched the query tier (no over-dispatch)

## Step 6: End-Gate + Close the Bead

You are **top-level** unless the caller passed a `nested` marker. With no marker, treat the request as a direct research request from the user.

**Nested mode:** skip the end-gate and return your findings to the caller.

**Top-level mode:** present the end-gate using your structured question tool. Three options:

1. **Start brainstorming:** invoke `Skill(beads-superpowers:brainstorming)`, passing the research document path as design input.
2. **Do further research:** run another round (Step 3 fan-out or a Step 4.5 gap-closing round).
3. **Accept & close the bead:** continue below.

**Capture what you learned.** At close, save proven insights that hold next month. Never save guesses, one-offs, or secrets (tokens, keys, PII: every later session reads them). No word such as token or key in the name: the start hides it. Name taken? Nothing is saved: pick another, or merge every fact and run only the second command. Ask before dropping one.

```bash
bd recall <kind>-<what-it-says> || # lesson, root-cause, pattern, correction, preference
{ bd remember --key <kind>-<what-it-says> -- "$(cat)"; } <<'LESSON'
<insight, no LESSON line>
LESSON
```

```bash
bd close <id> --reason "Research complete: <1-line summary of finding>"
```

If research revealed follow-up work, create the recommended beads. Stamp each per **Agent-Filed Bead Discipline** (`beads-superpowers:verification-before-completion`):

```bash
bd create "Follow-up: <title>" -t task -p <priority> --notes "Severity: <Critical|Important|Minor>
Confidence: <Confirmed|Speculative>
Evidence: <file:line / source / repro | none>"
```

Two or more go in one file with one command, each with its own stamp: read `../executing-plans/references/ledger-setup.md`.

## Red Flags / Anti-Rationalization

| Thought | Reality |
|---------|---------|
| "I already know the answer" | You might be wrong. Check sources. The document is for future sessions too. |
| "This is a simple question, I'll just answer verbally" | Iron Law: NO RESEARCH WITHOUT A DOCUMENT. Write it down. |
| "I'll skip the codebase search, this is a general topic" | The codebase might already have an implementation. Always check. |
| "I'll write the document later" | You won't. Write it now while the research is fresh. |
| "One source is enough" | Cross-reference across 3+ independent sources. Single-source findings get flagged. |
| "I'll skip the knowledge base check" | You might duplicate existing research. Always search first. |
| "The first pass answered it" | First passes miss the non-obvious. Run the Step-4 gap check. |
| "The source is about the right topic" | Topical ≠ supporting. The verify stage re-fetches the source independently and checks for a verbatim span that entails the claim. |
| "I'll hand the agents the whole topic" | Decompose. Give each agent one bounded sub-question + the 4-part contract. |
| "This needs 20 agents" | Cap at 10. Scale effort to the query tier. |
| "The cheaper recommendation is fine to default to" | Any recommendation that advises a shortcut, descope, material-risk trade-off, or security regression must be flagged as such and is never the default path (Production-Grade Doctrine). |

## Example

User asks: "How does Dolt handle merge conflicts?"

```
1. bd create "Research: Dolt merge conflict handling" -t task -p 2
2. bd memories "dolt merge" → check for prior research
3. Dispatch researcher (via ./researcher-prompt.md): "Research Dolt merge conflict resolution..."
   Dispatch @explore: "Search codebase for Dolt merge, conflict..."
4. Synthesize: researcher found cell-level merge docs, explore found bd dolt pull usage
5. Write to .internal/research/2026-05-01-dolt-merge-conflict-handling.md
5a. Secret/PII scan the summary, then create the knowledge-bead:
    printf '%s' "Dolt uses cell-level 3-way merge on SQL tables: conflicts are detected per cell, not via line-based diff, so there are no textual conflict markers. This repo already exercises the merge path via bd dolt pull/push (see the doc for the full write-up)." | \
    bd create "Dolt uses cell-level 3-way merge on SQL tables (no textual conflict markers)" -t research -l kb,rdd,beads-tooling --defer 2099-01-01 --metadata '{"doc":".internal/research/2026-05-01-dolt-merge-conflict-handling.md"}' --body-file - --silent
6. bd close <id> --reason "Research complete: Dolt uses cell-level merge on SQL tables"
```

## Integration

**Invoked by:** User on-demand, or during the research phase before planning. No other skill invokes this directly.

**Invokes:** `brainstorming` (via the top-level end-gate). Also dispatches @researcher and @explore agents in parallel internally.
