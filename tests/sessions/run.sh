#!/usr/bin/env bash
# run.sh: plays the eval cases tagged `session` in a throwaway container, with real git and bd.
#
#   run.sh --free [--case <glob>]
#     Loads each session with a fake model and no network. Fails when one does not load.
#   run.sh --paid <label> [--case <glob>] [--runs <n>] [--break <session>] [--cases <dir>] [--check-only]
#     Real models, on the sign-in of the evals. Ask before you run it.
#     --break cuts one piece of skill text first (breaks.py). --cases plays the cases in <dir>
#     in place of those in evals/. --check-only stops before Docker.
#     Writes .internal/evals/sessions/<label>/: result.json, eval.log and traces/.
#   run.sh --mark-read [--cases <dir>]
#     Records the files that run outside the sandbox. Run it only after you read each changed one in full.
#
# --root <dir> checks another checkout, for the tests. No paid run takes it.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
die() { echo "sessions: $*" >&2; exit 1; }
usage() { echo "usage: run.sh --free | --paid <label> | --mark-read. The top of the file lists the rest." >&2; exit 2; }
mode='' label='' glob='' runs='' cut='' cases='' check_only='' other_root=''
while [ $# -gt 0 ]; do
  case $1 in
    --free|--mark-read) [ -z "$mode" ] || usage; mode=${1#--}; shift; continue ;;
    --check-only) check_only=1; shift; continue ;;
  esac
  [ -n "${2:-}" ] || usage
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
[ -z "$cases" ] || cases=$(cd "$cases" && pwd)
cd "$ROOT"
RECORD=.internal/evals/read-in-full.json
OUT="$ROOT/.internal/evals/sessions/$label"
if [ "$mode" = paid ]; then
  [[ $label =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "the label may hold only letters, digits, dot, dash and underscore"
  [ ! -e "$OUT/result.json" ] || die "$label already has a result. Take another label"
  [ -z "$other_root" ] || [ -n "$check_only" ] || die "--root goes only with --check-only"
fi
if [ "$mode" != free ] && [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  git status --short --untracked-files=no; die "uncommitted changes. Commit them first"
fi

# What runs is this copy, and what is checked is this copy. It holds tracked files only.
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir "$T/plugin" "$T/cases"
git ls-files -z | tar --null -T - -cf - | tar -xf - -C "$T/plugin"
[ -z "$cases" ] || cp -R "$cases/." "$T/cases"
if [ -n "$(find "$T/plugin" "$T/cases" \( -type l -o -iname .mcp.json \) -print | sed "s|^$T/||" | tee /dev/stderr)" ]; then
  die "a symlink or an .mcp.json, listed above. Neither may be in the copy"
fi

if [ "$mode" != free ]; then
  # OUTSIDE: what runs outside the sandbox, beside the sign-in.
  python3 -I - "$mode" "$T" "$RECORD" "$(git rev-parse HEAD)" <<'P' || die "stopped before Docker"
import hashlib, json, pathlib, subprocess, sys
mode, top, record, commit = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3]), sys.argv[4]
OUTSIDE = ("hooks/", ".claude-plugin/", "tests/sessions/", "tests/agents/Dockerfile")
OUTSIDE_ANYWHERE = {"scaffold.sh", "case.yaml", "mocks"}
now = {}
for root, prefix in ((top / "plugin", ""), (top / "cases", "--cases ")):
    for f in sorted(root.rglob("*")):
        name = f.relative_to(root).as_posix()
        if f.is_file() and (OUTSIDE_ANYWHERE & set(name.lower().split("/")) or not prefix and name.startswith(OUTSIDE)):
            now[prefix + name] = hashlib.sha256(f.read_bytes()).hexdigest()
if mode == "mark-read":
    record.parent.mkdir(parents=True, exist_ok=True)
    record.write_text(json.dumps({"commit": commit, "files": now}, indent=1) + "\n", encoding="utf-8")
    print(f"sessions: {len(now)} files marked as read in full")
    sys.exit(0)
old = json.loads(record.read_text(encoding="utf-8")) if record.is_file() else {"commit": None, "files": {}}
was = old["files"]
changed = [n for n in now if was.get(n) != now[n]] + [n for n in was if n not in now and not n.startswith("--cases ")]
if not changed:
    sys.exit(0)
print("sessions: these run outside the sandbox, and changed since they were last read in full:" if old["commit"]
      else "sessions: no record says that these were read in full. They run outside the sandbox:")
print("\n".join("  " + n for n in changed), flush=True)
tracked = [n for n in changed if not n.startswith("--cases ")]
if old["commit"] and tracked:
    subprocess.run(["git", "--no-pager", "diff", "--no-ext-diff", old["commit"], "--", *tracked])
print("Read each one in full. Then run: just sessions --mark-read")
sys.exit(1)
P
fi
[ "$mode" != mark-read ] || exit 0

if [ -n "$cases" ]; then mv -f "$T/plugin/evals" "$T/evals-off"; mkdir "$T/plugin/evals"; mv -f "$T/cases" "$T/plugin/evals/cases"; fi
if [ -n "$cut" ]; then python3 -I "$T/plugin/tests/sessions/breaks.py" "$T/plugin" "$cut"; fi
if [ -n "$check_only" ]; then echo "sessions: checked. Nothing was started"; exit 0; fi

if ! { command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; }; then
  [ "$mode" = free ] || die "Docker is not running"
  echo "SKIP: sessions (Docker is not running)"; exit 0
fi
docker build -q --target sessions -t bsp-sessions "$T/plugin/tests/agents" >"$T/build.log" 2>&1 || { tail -5 "$T/build.log"; die "the image does not build"; }
# The sandbox of Claude Code needs these three to start inside a container. Never --privileged.
set -- --rm --security-opt seccomp=unconfined --security-opt systempaths=unconfined --security-opt apparmor=unconfined \
  -v "$T/plugin:/home/tester/source:ro"
inside=(bsp-sessions bash /home/tester/source/tests/sessions/inside.sh "$mode")
if [ -n "$glob" ]; then inside+=(--case "$glob"); fi
if [ "$mode" = free ]; then
  docker run --network none "$@" "${inside[@]}"
else
  if [ -n "$runs" ]; then inside+=(--runs "$runs"); fi
  mkdir -p "$OUT"
  docker run -v bsp-eval-login:/home/tester/.claude -v "$OUT:/home/tester/out" "$@" "${inside[@]}"
  [ -s "$OUT/result.json" ] || die "no result file in $OUT"
fi
