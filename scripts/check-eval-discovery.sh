#!/usr/bin/env bash
# Guard: a `claude plugin eval` run must discover exactly the tracked eval cases.
# Usage: check-eval-discovery.sh <aggregate-result.json> [ROOT]
#   Tracked set = dirs of `git -C ROOT ls-files -- ':(glob)skills/*/evals/*/prompt.md'`.
#   Result set  = cases[].dir of the result file (an absolute dir under ROOT is
#   made relative to ROOT).
#   Unfiltered (suite.caseFilter and suite.tagFilters both absent/empty): the
#   two sets must be equal. Filtered: at least one case must have run.
#   A missing, unreadable or malformed result file fails.
set -uo pipefail
RESULT="${1:-}"
ROOT="${2:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
if [ -z "$RESULT" ]; then
  echo "usage: check-eval-discovery.sh <aggregate-result.json> [ROOT]" >&2
  exit 2
fi
if [ ! -f "$RESULT" ]; then
  echo "EVAL-DISCOVERY FAIL: no result file at $RESULT (a run that finds no cases writes none)"
  exit 1
fi
TRACKED="$(git -C "$ROOT" ls-files -- ':(glob)skills/*/evals/*/prompt.md' 2>&1)" || {
  echo "EVAL-DISCOVERY FAIL: cannot list tracked cases in $ROOT: $TRACKED"
  exit 1
}
printf '%s\n' "$TRACKED" | python3 -I -c '
import json, os, sys
result, root = sys.argv[1], sys.argv[2]
tracked = {l[: -len("/prompt.md")] for l in sys.stdin.read().splitlines() if l.endswith("/prompt.md")}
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
except (OSError, ValueError, KeyError, TypeError, AttributeError) as e:
    print("EVAL-DISCOVERY FAIL: cannot read %s: %s: %s" % (result, type(e).__name__, e))
    sys.exit(1)
got = set(dirs)
if not suite.get("caseFilter") and not suite.get("tagFilters"):
    missing = sorted(tracked - got)
    extra = sorted(got - tracked)
    for d in missing:
        print("EVAL-DISCOVERY FAIL: missing " + d)
    for d in extra:
        print("EVAL-DISCOVERY FAIL: extra " + d)
    if missing or extra:
        sys.exit(1)
    print("eval-discovery: OK (%d of %d tracked cases)" % (len(got), len(tracked)))
else:
    if not got:
        print("EVAL-DISCOVERY FAIL: filtered run found 0 cases")
        sys.exit(1)
    print("eval-discovery: OK (filtered run, %d cases)" % len(got))
' "$RESULT" "$ROOT"
