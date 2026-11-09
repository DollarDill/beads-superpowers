#!/usr/bin/env bash
# run-in-container.sh — the launcher's containment rows under busybox ash and
# mksh, which macOS lacks. Runs tests/hooks/test-run-hook-cmd-unix.sh and
# tests/hooks/test-path-containment.sh in a pinned Alpine image (its /bin/sh is
# busybox ash; mksh, dash, bash, python3 and node are added), as a non-root
# user, with the repo mounted read-only. Both tests run every shell they find,
# so the output also holds the dash and bash rows for comparison.
# Opt-in (`just shells`); needs docker or podman and network for apk.
# Lives outside tests/hooks/ so `just hooks` does not pick it up.
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# alpine 3.22.8: busybox 1.37.0 (pinned by the digest); mksh R59, dash 0.5.12, bash 5.2 at authoring.
# Packages come from the live v3.22 repo, so they can move; the run prints the versions it used.
IMAGE="alpine:3.22.8@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f"

# shellcheck source=tests/installer/runtime-detect.sh
source "$REPO_ROOT/tests/installer/runtime-detect.sh"
RUNTIME=$(select_runtime) || exit 1
RUN_OPTS=()
if [ "$RUNTIME" = "podman" ]; then
  RUN_OPTS=(--security-opt label=disable)
fi

# shellcheck disable=SC2016 # expanded by the container's shell
"$RUNTIME" run --rm ${RUN_OPTS[@]+"${RUN_OPTS[@]}"} -v "$REPO_ROOT:/repo:ro" -w /repo "$IMAGE" sh -c '
  set -e
  apk add --no-cache -q bash dash mksh python3 nodejs >/dev/null
  ln -s /usr/bin/dash /bin/dash # the tests name /bin/dash, as on Debian and macOS
  adduser -D tester
  echo "image: alpine $(cat /etc/alpine-release); $(busybox | head -n 1); mksh $(mksh -c "echo \$KSH_VERSION"); $(apk info -ve dash 2>/dev/null); $(bash --version | head -n 1)"
  su tester -s /bin/sh -c "
    rc=0
    for t in tests/hooks/test-run-hook-cmd-unix.sh tests/hooks/test-path-containment.sh; do
      echo \"── \$t\"
      bash \"\$t\" || rc=1
    done
    exit \$rc
  "
'
