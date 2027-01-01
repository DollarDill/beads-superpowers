#!/usr/bin/env bash
# run.sh: plays the eval cases tagged `session` in a throwaway container, with real git and bd.
#
#   run.sh --free [--case <glob>]
#     Loads each session with a fake model and no network. Fails when one does not load.
#   run.sh --paid <label> --runs <n> [--case <glob>] [--break <session>] [--cases <dir>] [--check-only]
#     Real models, on the sign-in of the evals. Ask before you run it.
#     --break cuts one piece of skill text first (breaks.py). --cases plays the cases in <dir>
#     in place of those in evals/. --check-only stops before Docker, so it cannot check the image.
#     Writes .internal/evals/sessions/<label>/: result.json, eval.log and traces/.
#   run.sh --mark-read [--cases <dir>]
#     Builds the image, and records it with each file that can run outside the sandbox (read_in_full.py).
#     Run it only after you read each changed file in full.
#
# --root <dir> checks another checkout, for the tests. No paid run takes it.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
READ="$ROOT/tests/sessions/read_in_full.py"
die() { echo "sessions: $*" >&2; exit 1; }
usage() { echo "usage: run.sh --free | --paid <label> --runs <n> | --mark-read. The top of the file lists the rest." >&2; exit 2; }
mode='' label='' glob='' runs='' cut='' cases='' check_only='' other_root=''
while [ $# -gt 0 ]; do
  case $1 in
    --free|--mark-read) [ -z "$mode" ] || usage; mode=${1#--}; shift; continue ;;
    --check-only) check_only=1; shift; continue ;;
  esac
  # A value that starts with a dash is the next option, and the value is missing.
  [[ -n "${2:-}" && $2 != -* ]] || usage
  case $1 in
    --paid) [ -z "$mode" ] || usage; mode=paid; label=$2 ;;
    --case) glob=$2 ;;
    --runs) runs=$2 ;;
    --break) cut=$2 ;;
    --cases) cases=$2 ;;
    --root) other_root=1; ROOT=$(cd "$2" && pwd) ;;
    *) usage ;;
  esac
  shift 2
done
[ -n "$mode" ] || usage
[ "$mode" = paid ] || [ -z "$runs$cut$check_only" ] || die "--runs, --break and --check-only go only with --paid"
[ "$mode" != free ] || [ -z "$cases" ] || die "--cases goes only with --paid and --mark-read"
[[ -z $runs || $runs =~ ^[1-8]$ ]] || die "--runs takes a number from 1 to 8"
[ "$mode" != paid ] || [ -n "$runs$check_only" ] || die "--paid needs --runs <n>: how many times each session is paid for"
[ -z "$cases" ] || cases=$(cd "$cases" && pwd)
cd "$ROOT"
RECORD=.internal/evals/read-in-full.json
OUT="$ROOT/.internal/evals/sessions/$label"
if [ "$mode" = paid ]; then
  [[ $label =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "the label may hold only letters, digits, dot, dash and underscore"
  [ -z "$(ls -A "$OUT" 2>/dev/null)" ] || die "$label already has a folder with files. Take another label"
  [ -z "$other_root" ] || [ -n "$check_only" ] || die "--root goes only with --check-only"
fi
# The record of what was read is in .internal. A branch could bring its own, with git add -f. On macOS, .INTERNAL is the same folder.
if [ "$mode" != free ] && [ -n "$(git ls-files ':(icase).internal')" ]; then
  git ls-files ':(icase).internal'
  die "the branch brings files in .internal, listed above. One could be its own record of what was read. Take them out of git"
fi
if [ "$mode" != free ] && [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  git status --short --untracked-files=no; die "uncommitted changes. Commit them first"
fi

# What runs is this copy, and what is checked is this copy. It holds only the tracked files that a session uses.
if git ls-files -s | grep '^160000 '; then die "another repository inside this one, listed above. It may not be in the copy"; fi
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir "$T/plugin"
[ -z "$cases" ] || cp -R "$cases/." "$T/cases"
# Through a file: in a pipe, the reader can stop before the writer is done, and that stops the script.
python3 -I "$READ" list "$T" | tar --null -T - -cf "$T/plugin.tar"
tar -xf "$T/plugin.tar" -C "$T/plugin"
python3 -I "$READ" links "$T" || exit 1
[ "$mode" != paid ] || python3 -I "$READ" files "$T" "$RECORD" "$(git rev-parse HEAD)" || die "stopped before Docker"

build() { # sets $image, the ID of the image. A tag can move, an ID cannot.
  command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1 || die "Docker is not running"
  # Without this setting, each build adds its own time, and the ID is never the same twice.
  BUILDX_NO_DEFAULT_ATTESTATIONS=1 docker build -q --iidfile "$T/image" --target sessions -t bsp-sessions "$T/plugin/tests/agents" \
    >"$T/build.log" 2>&1 || { tail -5 "$T/build.log"; die "the image does not build"; }
  image=$(cat "$T/image")
}
if [ "$mode" = mark-read ]; then
  build; python3 -I "$READ" mark "$T" "$RECORD" "$(git rev-parse HEAD)" "$image"; exit
fi

if [ -n "$cases" ]; then mkdir -p "$T/plugin/evals"; mv -f "$T/cases" "$T/plugin/evals/cases"; fi
if [ -n "$cut" ]; then python3 -I "$T/plugin/tests/sessions/breaks.py" "$T/plugin" "$cut"; fi
if [ -n "$check_only" ]; then echo "sessions: checked. Nothing was started, and the image is not checked"; exit 0; fi

if [ "$mode" = free ] && ! { command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; }; then
  echo "SKIP: sessions (Docker is not running)"; exit 0
fi
build
[ "$mode" != paid ] || python3 -I "$READ" image "$T" "$RECORD" "$image" || exit 1
# The sandbox of Claude Code needs these three to start inside a container. Never --privileged.
set -- --rm --security-opt seccomp=unconfined --security-opt systempaths=unconfined --security-opt apparmor=unconfined \
  -v "$T/plugin:/home/tester/source:ro"
inside=("$image" bash /home/tester/source/tests/sessions/inside.sh "$mode")
if [ -n "$glob" ]; then inside+=(--case "$glob"); fi
if [ "$mode" = free ]; then
  docker run --network none "$@" "${inside[@]}"
else
  inside+=(--runs "$runs")
  mkdir -p "$OUT"
  docker run -v bsp-eval-login:/home/tester/.claude -v "$OUT:/home/tester/out" "$@" "${inside[@]}"
  [ -s "$OUT/result.json" ] || die "no result file in $OUT"
fi
