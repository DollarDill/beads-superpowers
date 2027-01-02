# beads-superpowers check-suite — tool, not gate. Run when touching harness plumbing
# (hooks/, manifests, .opencode/). Skill QUALITY testing lives in
# evals/<skill>/ (`claude plugin eval` cases; release gate: `just evalgate`).

default: check

# Fast deterministic set (fresh-clone deps: bash + python3 + just)
check: guards hooks manifests contracts

guards:
    bash scripts/run-guards.sh

hooks:
    bash scripts/run-hook-tests.sh

manifests:
    bash tests/manifests/test-manifest-validation.sh
    bash tests/manifests/test-agent-guides.sh

contracts:
    bash scripts/run-contracts.sh

# Guard-the-guards: mutations that must FAIL (added in Task 7)
selftest:
    bash tests/selftest.sh
    bash tests/manifests/selftest.sh
    bash tests/skills/selftest-doctrine-floor.sh
    bash tests/skills/selftest-skill-size.sh
    bash tests/skills/selftest-skill-references.sh
    bash tests/skills/selftest-secret-echo.sh
    bash tests/skills/selftest-eval-gate.sh
    bash tests/skills/selftest-eval-scaffolds.sh
    bash tests/skills/selftest-eval-discovery.sh
    bash scripts/check-convention-sync.sh --self-test

# Release eval gate: every skill changed since origin/main has core-fire,
# core-nofire and core-behaviour cases, and every handover between skills has a
# session. Release-time only — not part of check. Both checks always run.
evalgate:
    rc=0; bash scripts/check-eval-gate.sh || rc=$?; python3 -I scripts/check-handovers.py --release || rc=1; exit $rc

# Baseline eval: one skill's cases against <ref> (snapshot) and the working tree,
# per-case with-arm pass rates side by side. Spends API credit. EVALBASE_RUNS=<n> sets runs.
# <ref> must be a commit you trust (its plugin code runs in the eval). Run from a worktree.
evalbase REF SKILL CASE="":
    bash scripts/eval-baseline.sh {{quote(REF)}} {{quote(SKILL)}} {{ if CASE == "" { "" } else { quote(CASE) } }}

# Shellcheck gate over tracked .sh with baseline + visible-SKIP
lint:
    bash scripts/lint-shell.sh

# Opt-in (extra deps)
server:
    cd tests/brainstorm-server && npm install --no-audit --no-fund && npm test && bash start-server.test.sh && bash windows-lifecycle.test.sh && bash teardown.test.sh

# Launcher containment rows under busybox ash, mksh, dash, bash (pinned Alpine container)
shells:
    bash tests/shells/run-in-container.sh

# Install the plugin in six real agents, offline, and check what a fake model is given.
# Name one to run it alone: just agents muse. Needs Docker.
agents *NAMES:
    bash tests/agents/run.sh {{NAMES}}

# Play whole sessions in a container. Alone, it runs the free test of the runner. Needs Docker.
# --free loads the real cases with a fake model. --paid <label> --runs <n> spends money: ask first.
[positional-arguments]
sessions *ARGS:
    if [ $# = 0 ]; then bash tests/sessions/test-runner.sh; else bash tests/sessions/run.sh "$@"; fi
