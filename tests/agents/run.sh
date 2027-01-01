#!/usr/bin/env bash
# run.sh [agent ...]: install this plugin in real agents, and check what reaches the model.
#
# Each agent runs in its own container with no network. A fake model in the same
# container records what it is sent, so no account is needed and nothing is paid.
# It proves what the model is given. It cannot prove what a real model then does.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1 || { echo "SKIP: agents (Docker is not running)"; exit 0; }
[ $# -gt 0 ] || set -- claude qwen grok muse opencode1 opencode2
T=$(mktemp -d) || exit 1; trap 'rm -rf "$T"' EXIT
mkdir "$T/plugin" && git ls-files -z --cached --others --exclude-standard | xargs -0 tar -cf - 2>/dev/null | tar -xf - -C "$T/plugin"
one() {
  docker build -q --target "$1" -t "bsp-agent-$1" tests/agents >"$T/$1.build" 2>&1 || { echo "FAIL: $1: the image does not build"; tail -5 "$T/$1.build"; return 1; }
  docker run --rm --network none -v "$T/plugin:/plugin:ro" "bsp-agent-$1" bash /plugin/tests/agents/session.sh "$1"
}
# This build only fills the cache. As an image it would have no tag, and each run would leave one more behind.
docker build -q --output type=cacheonly --target base tests/agents >/dev/null || { echo "FAIL: the base image does not build"; exit 1; }
for a in "$@"; do { one "$a" >"$T/$a.log" 2>&1; echo $? >"$T/$a.rc"; } & done; wait
rc=0; for a in "$@"; do cat "$T/$a.log"; [ "$(cat "$T/$a.rc")" = 0 ] || rc=1; done
exit "$rc"
