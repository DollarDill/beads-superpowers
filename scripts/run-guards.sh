#!/usr/bin/env bash
# run-guards.sh — every deterministic guard, one entrypoint. Tool, not gate.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT" || exit
rc=0
run() { echo "── $1"; shift; if "$@"; then echo "   PASS"; else echo "   FAIL"; rc=1; fi; }

run "todowrite gate"        bash scripts/check-todowrite.sh
run "todowrite gate (.claude)" bash scripts/check-todowrite.sh .claude/skills
run "agent bead stamp"      bash scripts/check-agent-bead-stamp.sh
run "convention sync"       bash scripts/check-convention-sync.sh
run "skill count guard"     bash scripts/check-skill-count.sh
run "version sync"          bash scripts/bump-version.sh --check
run "skill frontmatter"     python3 scripts/check-skill-frontmatter.py
run "shell lint"            bash scripts/lint-shell.sh
run "askuser genericization" bash scripts/check-askuser-genericization.sh
run "askuser genericization (.claude)" bash scripts/check-askuser-genericization.sh .claude/skills
run "model genericization"  bash scripts/check-model-genericization.sh
run "model genericization (.claude)" bash scripts/check-model-genericization.sh .claude/skills
run "skill ref namespacing"  bash scripts/check-skill-ref-namespace.sh
run "skill ref namespacing (.claude)" bash scripts/check-skill-ref-namespace.sh .claude/skills
run "adr gitignored"        bash scripts/check-adr-gitignored.sh
run "agents import"         bash scripts/check-agents-import.sh
run "plain characters"      bash scripts/check-plain-characters.sh
run "letters in pictures" bash scripts/check-picture-letters.sh
run "commands in tables"  bash scripts/check-docs-tables.sh
run "kb label vocab"        bash scripts/check-kb-labels.sh
run "kb doc reconciliation" bash scripts/check-kb-doc-reconciliation.sh
run "guardrail floor"       bash scripts/check-guardrail-floor.sh
run "skill size"            bash scripts/check-skill-size.sh
run "doctrine floor"        bash scripts/check-doctrine-floor.sh
run "bd options"          python3 -I scripts/check-bd-options.py
run "secret echo"           bash scripts/check-secret-echo.sh
run "eval scaffolds"        bash scripts/check-eval-scaffolds.sh
run "question evals"        python3 -I scripts/check-question-evals.py
run "handovers"             python3 -I scripts/check-handovers.py
exit "$rc"
