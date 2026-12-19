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
  for pat in "$@"; do grep -Eq -- "$pat" < <(printf '%s\n' "$out") || ok=0; done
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

# --union (9bcki): the release scored run is split (Write/Edit cases get their own
# run), so every run is filtered. --union takes all the runs' result files: each
# must find at least one case, no case may be found by two runs, and together they
# must find exactly the tracked cases, filtered or not.
union() {  # label expected-exit "file:json"... -- expected-line-regex...
  local label="$1" want="$2" out rc ok=1 pat n=0
  local -a files=()
  shift 2
  while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do
    n=$((n + 1))
    if [ "${1#*:}" != "-" ]; then printf '%s' "${1#*:}" > "$T/${1%%:*}"; fi
    files+=("$T/${1%%:*}"); shift
  done
  shift
  out="$(GIT_CONFIG_GLOBAL=/dev/null bash "$GUARD" --union --root "$FIX" "${files[@]}" 2>&1)"; rc=$?
  [ "$rc" -eq "$want" ] || ok=0
  for pat in "$@"; do grep -Eq -- "$pat" <<< "$out" || ok=0; done
  if [ "$ok" -eq 1 ]; then echo "OK   union: $label"; else echo "FAIL union: $label (exit $rc): $out"; FAIL=1; fi
}
w='{"suite":{"tagFilters":["grant-write"]},"cases":[{"dir":"skills/a/evals/c1"}]}'
o='{"suite":{"tagFilters":["no-grant"]},"cases":[{"dir":"skills/b/evals/c2"}]}'
# 9 two filtered runs that partition the tracked set
union "split runs cover the set" 0 "w.json:$w" "o.json:$o" -- \
  '^eval-discovery: OK \(union of 2 runs, 2 of 2 tracked cases\)$'
# 10 a tracked case no run found
union "missing" 1 "w.json:$w" -- '^EVAL-DISCOVERY FAIL: missing skills/b/evals/c2$'
# 11 a stray untracked case, such as an .internal/evals probe
union "extra" 1 "w.json:$w" \
  "o.json:{\"suite\":{\"tagFilters\":[\"no-grant\"]},\"cases\":[{\"dir\":\"skills/b/evals/c2\"},{\"dir\":\".internal/evals/calib/p1\"}]}" -- \
  '^EVAL-DISCOVERY FAIL: extra \.internal/evals/calib/p1$'
# 12 a case found by two runs (it ran with the wrong grant in one of them)
union "overlap" 1 "w.json:$w" \
  "o.json:{\"suite\":{\"tagFilters\":[\"no-grant\"]},\"cases\":$cases2}" -- \
  "^EVAL-DISCOVERY FAIL: overlap skills/a/evals/c1 \(in $T/w\.json and $T/o\.json\)$"
# 13 the same file twice is an overlap, never a pass
union "same file twice" 1 "w.json:{\"suite\":{},\"cases\":$cases2}" "w.json:-" -- '^EVAL-DISCOVERY FAIL: overlap '
# 14 a run that found nothing fails even when the others cover the set
union "empty run" 1 "w.json:{\"suite\":{},\"cases\":$cases2}" 'e.json:{"suite":{"tagFilters":["x"]},"cases":[]}' -- \
  "^EVAL-DISCOVERY FAIL: $T/e\.json found 0 cases$"
# 15 a missing result file (a run that found no cases writes none)
union "missing file" 1 "w.json:{\"suite\":{},\"cases\":$cases2}" "none.json:-" -- \
  "^EVAL-DISCOVERY FAIL: no result file at $T/none\.json \(a run that finds no cases writes none\)$"
# 16 a malformed file
union "malformed" 1 "w.json:$w" 'o.json:{"suite": {' -- '^EVAL-DISCOVERY FAIL: cannot read '
# 17 no result files at all is a usage error
out="$(bash "$GUARD" --union --root "$FIX" 2>&1)"; rc=$?
if [ "$rc" -eq 2 ] && grep -q '^usage: ' <<< "$out"; then echo "OK   union: no files"; else echo "FAIL union: no files ($rc): $out"; FAIL=1; fi

exit "$FAIL"
