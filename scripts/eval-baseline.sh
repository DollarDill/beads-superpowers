#!/usr/bin/env bash
# eval-baseline.sh — `just evalbase <ref> <skill> [case-glob]`: run one skill's
# eval cases against the plugin as it was at <ref> and as it is in the working
# tree, and print a per-case comparison.
#
# What is compared: the working tree's cases from skills/<skill>/evals/ (both
# sides run the SAME case files), against two plugins:
#   old(<ref>)  a `git archive` snapshot of <ref>, in a temp dir outside the repo
#   new(HEAD)   this working tree (HEAD plus any uncommitted changes)
# For each case the table prints the `with` arm's pass rate on each side as
# passed/total runs (a run passes when plugin eval marks it passed), and
# delta = new rate minus old rate. The `without` (no-plugin) arm is not compared.
#
# Usage: eval-baseline.sh <ref> <skill> [case-glob]
#   EVALBASE_RUNS=<n>  pass --runs=<n> to both runs (default: each case's own runs)
# Exit: 0 both runs found and converted; 1 a step failed; 2 bad input (no eval run).
#
# Input hardening: <ref> is resolved to a commit SHA first, and only the SHA is
# used afterwards; <skill> and the case glob are checked against fixed patterns
# before any use in a path; every value that reaches `claude` is joined to its
# option name (--case=<glob>), so none can be read as an option of its own.
#
# Steps: snapshot (`git archive <sha> | tar -x`), delete the snapshot's root
# evals/ and every skills/*/evals/, copy the working tree's skills/<skill>/evals/
# in, run scripts/check-eval-scaffolds.sh on the copied scaffolds (abort on
# failure, before any eval), then `claude plugin eval` on each side with the same
# flags, then scripts/check-eval-discovery.sh and scripts/eval-to-skill-creator.py
# on each result. Results (run.json, plugin eval's own results, adapter output)
# go to evals/results/evalbase-<timestamp>/ (gitignored); the snapshot is
# removed at exit. --keep-temp keeps plugin eval's scaffold dirs; their paths are
# printed at the end.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() { echo "usage: just evalbase <ref> <skill> [case-glob]   (EVALBASE_RUNS=<n> to set runs)" >&2; exit 2; }
die2() { echo "evalbase: $*" >&2; exit 2; }
die1() { echo "evalbase: $*" >&2; exit 1; }

if [ $# -lt 2 ] || [ $# -gt 3 ]; then usage; fi
REF="$1" SKILL="$2" CASE="${3:-}" RUNS="${EVALBASE_RUNS:-}"

SHA="$(git -C "$REPO_ROOT" rev-parse --verify -q --end-of-options "$REF^{commit}")" \
  || die2 "unknown ref: $REF"
SHORT="$(git -C "$REPO_ROOT" rev-parse --short=7 "$SHA")" || die1 "cannot shorten $SHA"

re='^[a-z0-9][a-z0-9-]*$'
[[ $SKILL =~ $re ]] || die2 "invalid skill name: $SKILL (want $re)"
EVALS="$REPO_ROOT/skills/$SKILL/evals"
if [ ! -d "$EVALS" ] || [ -L "$EVALS" ]; then die2 "no skills/$SKILL/evals/ in the working tree"; fi
re='^[A-Za-z0-9_*?][A-Za-z0-9_.*?-]*$'
if [ -n "$CASE" ] && ! [[ $CASE =~ $re ]]; then die2 "invalid case glob: $CASE (want $re)"; fi
re='^[1-9][0-9]*$'
if [ -n "$RUNS" ] && ! [[ $RUNS =~ $re ]]; then die2 "invalid EVALBASE_RUNS: $RUNS (want a positive integer)"; fi

# The cases both runs will select (plugin eval: --case globs the name, * and ? only).
names=() n_grant=0 n_other=0
for d in "$EVALS"/*/; do
  name="$(basename "$d")"
  [ -f "$d/prompt.md" ] || continue
  if [ -n "$CASE" ]; then
    # shellcheck disable=SC2254  # the glob is the pattern on purpose (validated above)
    case "$name" in $CASE) ;; *) continue ;; esac
  fi
  names+=("$name")
  tags="$(awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } /^tags:/ { sub(/^tags:/, ""); print; exit }' "$d/prompt.md")"
  if printf '%s\n' "$tags" | tr -d '[] ' | tr ',' '\n' | grep -qx grant-write; then
    n_grant=$((n_grant + 1))
  else
    n_other=$((n_other + 1))
  fi
done
if [ "${#names[@]}" -eq 0 ]; then die2 "no case in skills/$SKILL/evals matches '${CASE:-*}'"; fi
# One run grants tools to every case in it, so a run is all grant-write or none.
# Never Bash.
GRANT=()
if [ "$n_grant" -gt 0 ] && [ "$n_other" -gt 0 ]; then
  die2 "the selected cases mix grant-write ($n_grant) and other ($n_other) cases; narrow the case glob so a run is all one kind"
elif [ "$n_grant" -gt 0 ]; then
  GRANT=(--allow-tools Write Edit)
fi

# ── snapshot ────────────────────────────────────────────────────────────────
TMPROOT="${TMPDIR:-/tmp}"
SNAP="$(mktemp -d "${TMPROOT%/}/eval-baseline.XXXXXX")" || die1 "mktemp failed"
trap 'rm -rf "$SNAP"' EXIT
PLUGIN="$SNAP/plugin"
mkdir -p "$PLUGIN" "$SNAP/cwd" || die1 "cannot create $SNAP"
git -C "$REPO_ROOT" archive --format=tar "$SHA" | tar -x -f - -C "$PLUGIN" \
  || die1 "git archive $SHA failed"
rm -rf "$PLUGIN/evals"
for d in "$PLUGIN"/skills/*/evals; do rm -rf "$d"; done
if [ ! -d "$PLUGIN/skills/$SKILL" ]; then
  echo "evalbase: note: skills/$SKILL does not exist at $SHORT; the old side runs without it"
fi
if ! { mkdir -p "$PLUGIN/skills/$SKILL" && cp -Rf "$EVALS" "$PLUGIN/skills/$SKILL/evals"; }; then
  die1 "cannot copy skills/$SKILL/evals into the snapshot"
fi

# The working tree's guard, placed in the snapshot's scripts/ so its exemption
# list (paths relative to the script's repo) resolves against the snapshot.
GUARD="$PLUGIN/scripts/.evalbase-check-eval-scaffolds.sh"
if ! { mkdir -p "$PLUGIN/scripts" && cp -f "$REPO_ROOT/scripts/check-eval-scaffolds.sh" "$GUARD"; }; then
  die1 "cannot copy the scaffold guard"
fi
scaffolds=()
for d in "$PLUGIN/skills/$SKILL/evals"/*/; do
  if [ -f "$d/case.yaml" ] || [ -f "$d/scaffold.sh" ]; then scaffolds+=("${d%/}/scaffold.sh"); fi
done
if [ "${#scaffolds[@]}" -gt 0 ]; then
  bash "$GUARD" "${scaffolds[@]}" || die1 "scaffold guard failed; no eval run"
fi
rm -f "$GUARD"

# ── eval runs ───────────────────────────────────────────────────────────────
RESULTS="$REPO_ROOT/evals/results/evalbase-$(date -u +%Y%m%dT%H%M%SZ)-$$"
mkdir -p "$RESULTS" || die1 "cannot create $RESULTS"
# --trust-plugin: both plugin dirs are this repo's own code (the snapshot is a
# git archive of this repo at a resolved SHA), and a non-interactive run in a
# directory not yet trusted fails.
FLAGS=(--scaffold --keep-temp --judge-model=opus --no-publish --trust-plugin "--tag=$SKILL")
if [ -n "$CASE" ]; then FLAGS+=("--case=$CASE"); fi
if [ -n "$RUNS" ]; then FLAGS+=("--runs=$RUNS"); fi

run_side() {  # side plugin-dir
  local out="$RESULTS/$1" erc
  mkdir -p "$out" || return 1
  echo "== $1: claude plugin eval $2"
  # The cwd holds no copy of the plugin; stdin is closed so nothing can prompt.
  (cd "$SNAP/cwd" && claude plugin eval "$2" ${GRANT[@]+"${GRANT[@]}"} "${FLAGS[@]}" \
    "--output-dir=$out" "--json=$out/run.json" </dev/null)
  erc=$?
  echo "== $1: plugin eval exit $erc (below-threshold cases exit 1; the table shows them)"
  bash "$REPO_ROOT/scripts/check-eval-discovery.sh" "$out/run.json" "$REPO_ROOT" || return 1
  python3 -I "$REPO_ROOT/scripts/eval-to-skill-creator.py" "$out/run.json" --out "$out/skill-creator" || return 1
}
run_side old "$PLUGIN" || die1 "old($SHORT) run failed; results so far in $RESULTS"
run_side new "$REPO_ROOT" || die1 "new(HEAD) run failed; results so far in $RESULTS"

# ── compare ─────────────────────────────────────────────────────────────────
python3 -I - "$RESULTS" "$PLUGIN" "$REPO_ROOT" "$SKILL" "$SHORT" "${names[@]}" <<'PY' || exit 1
import json, os, sys
results, old_root, new_root, skill, short = sys.argv[1:6]
want = sorted(sys.argv[6:])
errors, kept, sides = [], set(), {}
for side, root in (("old", old_root), ("new", new_root)):
    with open(os.path.join(results, side, "run.json"), encoding="utf-8") as f:
        data = json.load(f)
    rates = {}
    for c in data["cases"]:
        d = c["dir"]
        if os.path.isabs(d):
            d = os.path.relpath(os.path.realpath(d), os.path.realpath(root))
        if d != "skills/%s/evals/%s" % (skill, c["name"]):
            errors.append("%s: case outside skills/%s/evals: %s" % (side, skill, d))
            continue
        arms = c.get("arms") or {}
        runs = arms.get("with") or []
        rates[c["name"]] = (sum(1 for r in runs if r.get("passed") is True), len(runs))
        for arm in arms.values():
            for r in arm or []:
                tp = r.get("tracePath")
                if isinstance(tp, str) and os.path.isabs(tp):
                    kept.add(os.path.dirname(os.path.dirname(tp)))
    if sorted(rates) != want and not errors:
        errors.append("%s: ran %s, expected %s" % (side, sorted(rates), want))
    sides[side] = rates
if errors:
    for e in errors:
        print("EVALBASE FAIL: " + e)
    sys.exit(1)
def rate(pt):
    return pt[0] / pt[1] if pt[1] else None
rows = [("case", "old(%s)" % short, "new(HEAD)", "delta")]
for n in want:
    o, w = sides["old"][n], sides["new"][n]
    ro, rn = rate(o), rate(w)
    delta = "%+.2f" % (rn - ro) if ro is not None and rn is not None else "n/a"
    rows.append((n, "%d/%d" % o, "%d/%d" % w, delta))
width = [max(len(r[i]) for r in rows) for i in range(4)]
print()
for r in rows:
    print("  ".join(r[i].ljust(width[i]) for i in range(4)).rstrip())
print()
print("results:  " + results)
for side in ("old", "new"):
    print("  %s:  %s  adapter: %s" % (side, os.path.join(results, side, "run.json"),
                                      os.path.join(results, side, "skill-creator")))
print("kept temp dirs (--keep-temp):")
for k in sorted(kept) or ["(none recorded)"]:
    print("  " + k)
PY
echo "snapshot $SNAP is removed at exit"
