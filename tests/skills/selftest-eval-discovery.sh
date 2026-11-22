#!/usr/bin/env bash
# Selftest for scripts/check-eval-discovery.sh: a hermetic fixture repo with two
# tracked cases, plus aggregate-result.json fixtures for each verdict.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GUARD="$HERE/../../scripts/check-eval-discovery.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
FIX="$T/repo"
mkdir -p "$FIX/skills/a/evals/c1" "$FIX/skills/b/evals/c2"
printf -- '---\ndescription: "f"\n---\nx\n' > "$FIX/skills/a/evals/c1/prompt.md"
printf -- '---\ndescription: "f"\n---\nx\n' > "$FIX/skills/b/evals/c2/prompt.md"
gitc() {
  GIT_CONFIG_GLOBAL=/dev/null git -C "$FIX" -c user.name=selftest \
    -c user.email=selftest@invalid -c commit.gpgsign=false \
    -c init.defaultBranch=main -c core.hooksPath=/dev/null "$@"
}
gitc init -q && gitc add skills && gitc commit -qm base

FAIL=0
run() {  # label json-text expected-exit expected-line-regex...
  local label="$1" json="$2" want="$3" out rc f="$T/r.json"
  shift 3
  printf '%s' "$json" > "$f"
  out="$(GIT_CONFIG_GLOBAL=/dev/null bash "$GUARD" "$f" "$FIX" 2>&1)"; rc=$?
  local ok=1
  [ "$rc" -eq "$want" ] || ok=0
  local pat
  for pat in "$@"; do printf '%s\n' "$out" | grep -Eq -- "$pat" || ok=0; done
  if [ "$ok" -eq 1 ]; then echo "OK   $label"; else echo "FAIL $label (exit $rc): $out"; FAIL=1; fi
}
cases2='[{"dir":"skills/a/evals/c1"},{"dir":"skills/b/evals/c2"}]'

# 1 missing file
out="$(bash "$GUARD" "$T/none.json" "$FIX" 2>&1)"; rc=$?
if [ "$rc" -eq 1 ] && [ "$out" = "EVAL-DISCOVERY FAIL: no result file at $T/none.json (a run that finds no cases writes none)" ]; then
  echo "OK   missing file"; else echo "FAIL missing file ($rc): $out"; FAIL=1; fi
# 2 unfiltered equal
run "unfiltered equal" "{\"suite\":{},\"cases\":$cases2}" 0 '^eval-discovery: OK \(2 of 2 tracked cases\)$'
# 3 unfiltered, tracked case absent
run "unfiltered missing" '{"suite":{"caseFilter":"","tagFilters":[]},"cases":[{"dir":"skills/a/evals/c1"}]}' 1 \
  '^EVAL-DISCOVERY FAIL: missing skills/b/evals/c2$'
# 4 unfiltered, untracked extra
run "unfiltered extra" "{\"suite\":{},\"cases\":[{\"dir\":\"skills/a/evals/c1\"},{\"dir\":\"skills/b/evals/c2\"},{\"dir\":\".internal/evals/calib/p1\"}]}" 1 \
  '^EVAL-DISCOVERY FAIL: extra \.internal/evals/calib/p1$'
# 5 caseFilter with a case
run "caseFilter ok" '{"suite":{"caseFilter":"c1"},"cases":[{"dir":"skills/a/evals/c1"}]}' 0 '^eval-discovery: OK \(filtered run, 1 cases\)$'
# 6 tagFilters with zero cases
run "tagFilters zero" '{"suite":{"tagFilters":["x"]},"cases":[]}' 1 '^EVAL-DISCOVERY FAIL: filtered run found 0 cases$'
# 7 malformed JSON must fail
run "malformed json" '{"suite": {' 1 '^EVAL-DISCOVERY FAIL: '
# 8 absolute dirs under ROOT are normalised
run "absolute dirs" "{\"suite\":{},\"cases\":[{\"dir\":\"$FIX/skills/a/evals/c1\"},{\"dir\":\"$FIX/skills/b/evals/c2\"}]}" 0 '^eval-discovery: OK \(2 of 2'

exit "$FAIL"
