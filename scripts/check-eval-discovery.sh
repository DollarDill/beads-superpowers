#!/usr/bin/env bash
# Guard: a `claude plugin eval` run must discover exactly the tracked eval cases.
# Usage: check-eval-discovery.sh <aggregate-result.json> [ROOT]
#        check-eval-discovery.sh --union [--root ROOT] <aggregate-result.json>...
#   Tracked set = dirs of `git -C ROOT ls-files -- ':(glob)skills/*/evals/*/prompt.md'`.
#   Result set  = cases[].dir of the result file (an absolute dir under ROOT is
#   made relative to ROOT).
#   Unfiltered (suite.caseFilter and suite.tagFilters both absent/empty): the
#   two sets must be equal. Filtered: at least one case must have run.
#   --union (9bcki), for a whole suite split across runs (Write/Edit cases get
#   their own run, so every run is filtered): each run must find at least one
#   case, no case may be found by two runs, and the union must equal the tracked
#   set, whatever the filters.
#   A missing, unreadable or malformed result file fails.
set -uo pipefail
USAGE="usage: check-eval-discovery.sh <aggregate-result.json> [ROOT]
       check-eval-discovery.sh --union [--root ROOT] <aggregate-result.json>..."
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE=single
if [ "${1:-}" = "--union" ]; then
  MODE=union; shift
  if [ "${1:-}" = "--root" ]; then
    [ "$#" -ge 2 ] || { echo "$USAGE" >&2; exit 2; }
    ROOT="$2"; shift 2
  fi
  [ "$#" -ge 1 ] || { echo "$USAGE" >&2; exit 2; }
else
  [ -n "${1:-}" ] || { echo "$USAGE" >&2; exit 2; }
  ROOT="${2:-$ROOT}"
  set -- "$1"
fi
for RESULT in "$@"; do
  if [ ! -f "$RESULT" ]; then
    echo "EVAL-DISCOVERY FAIL: no result file at $RESULT (a run that finds no cases writes none)"
    exit 1
  fi
done
TRACKED="$(git -C "$ROOT" ls-files -- ':(glob)skills/*/evals/*/prompt.md' 2>&1)" || {
  echo "EVAL-DISCOVERY FAIL: cannot list tracked cases in $ROOT: $TRACKED"
  exit 1
}
python3 -I -c '
import json, os, sys
mode, root, results = sys.argv[1], sys.argv[2], sys.argv[3:]
tracked = {l[: -len("/prompt.md")] for l in sys.stdin.read().splitlines() if l.endswith("/prompt.md")}
def read(result):
    try:
        with open(result, encoding="utf-8") as f:
            data = json.load(f)
        suite = data.get("suite") or {}
        dirs = []
        for c in data["cases"]:
            d = c["dir"]
            if os.path.isabs(d):
                rel = os.path.relpath(d, root)
                d = d if rel.startswith("..") else rel
            dirs.append(d)
        filtered = bool(suite.get("caseFilter") or suite.get("tagFilters"))
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as e:
        print("EVAL-DISCOVERY FAIL: cannot read %s: %s: %s" % (result, type(e).__name__, e))
        sys.exit(1)
    return set(dirs), filtered
def exact(got):
    missing = sorted(tracked - got)
    extra = sorted(got - tracked)
    for d in missing:
        print("EVAL-DISCOVERY FAIL: missing " + d)
    for d in extra:
        print("EVAL-DISCOVERY FAIL: extra " + d)
    return not (missing or extra)
if mode == "single":
    got, filtered = read(results[0])
    if not filtered:
        if not exact(got):
            sys.exit(1)
        print("eval-discovery: OK (%d of %d tracked cases)" % (len(got), len(tracked)))
    else:
        if not got:
            print("EVAL-DISCOVERY FAIL: filtered run found 0 cases")
            sys.exit(1)
        print("eval-discovery: OK (filtered run, %d cases)" % len(got))
    sys.exit(0)
ok, seen = True, {}
for result in results:
    got, _ = read(result)
    if not got:
        print("EVAL-DISCOVERY FAIL: %s found 0 cases" % result)
        ok = False
    for d in sorted(got):
        if d in seen:
            print("EVAL-DISCOVERY FAIL: overlap %s (in %s and %s)" % (d, seen[d], result))
            ok = False
        else:
            seen[d] = result
ok = exact(set(seen)) and ok
if not ok:
    sys.exit(1)
print("eval-discovery: OK (union of %d runs, %d of %d tracked cases)" % (len(results), len(seen), len(tracked)))
' "$MODE" "$ROOT" "$@" <<< "$TRACKED"
