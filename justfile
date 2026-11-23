# beads-superpowers check-suite — tool, not gate. Run when touching harness plumbing
# (hooks/, install.sh, manifests, .opencode/). Skill QUALITY testing lives in
# skills/<skill>/evals/ (`claude plugin eval` cases; release gate: `just evalgate`).

default: check

# Fast deterministic set (fresh-clone deps: bash + python3 + just)
check: guards hooks manifests contracts shape

guards:
    bash scripts/run-guards.sh

hooks:
    bash scripts/run-hook-tests.sh

manifests:
    bash tests/manifests/test-manifest-validation.sh

contracts:
    bash scripts/run-contracts.sh

# Install-shape suite: 12 harnesses (Tier A ×3 full artifacts, Tier B ×9 hint+manifest)
shape HARNESS="all":
    bash tests/install-shape/run.sh {{HARNESS}}

# Guard-the-guards: mutations that must FAIL (added in Task 7)
selftest:
    bash tests/install-shape/selftest.sh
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
# core-nofire and core-behaviour cases. Release-time only — not part of check.
evalgate:
    bash scripts/check-eval-gate.sh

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
    cd tests/brainstorm-server && npm install --no-audit --no-fund && npm test && bash windows-lifecycle.test.sh && bash teardown.test.sh

docker:
    bash tests/installer/run-tests.sh

# Launcher containment rows under busybox ash, mksh, dash, bash (pinned Alpine container)
shells:
    bash tests/shells/run-in-container.sh
