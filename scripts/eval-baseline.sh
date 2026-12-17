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
#   <ref> must be a commit you trust: the old side loads the plugin code at <ref>
#   (its hooks and skills run in the eval, as you).
#   EVALBASE_RUNS=<n>  pass --runs=<n> to both runs (default: each case's own runs)
# Exit: 0 both runs found and converted; 1 a step failed; 2 bad input (no eval run).
# Run it from a worktree: plugin eval picks up every directory named evals on
# disk under the plugin root, so a root holding another checkout (.worktrees/*,
# a nested worktree or clone) is refused.
#
# Input hardening: <ref> is resolved to a commit SHA first, and only the SHA is
# used afterwards; <skill> and the case glob are checked against fixed patterns
# before any use in a path; every value that reaches `claude` is joined to its
# option name (--case=<glob>), so none can be read as an option of its own.
#
# Snapshot safety: a ref whose tree holds a symlink at or under skills/,
# scripts/ or evals/ (the paths the snapshot steps delete, create and copy
# into) is refused before the snapshot, checked in git (any ASCII case); after
# extraction the same paths are checked on disk (find -type l), which also
# catches a name the filesystem folds to one of them. A symlink elsewhere (the
# root AGENTS.md) is left alone.
#
# Grants: a case is grant-write when its prompt.md front matter (between the
# first two --- lines, one-line [a, b] lists) has allowed_tools listing Write or
# Edit AND a tag carrying a write marker (grant-write, *-grant-write or
# *-agent-write). A selected case where the two disagree is refused (exit 2).
# One plugin eval run grants its tools to every case in it, so a run is
# all grant-write cases (--allow-tools Write Edit) or none; never Bash. A
# selection that mixes the two runs one invocation per case (--case=<name>):
# --case takes one glob and --tag filters OR together, so the working tree,
# which holds every skill's cases, cannot be split into two filtered runs.
# Both sides get the same invocation list with the same flags.
#
# Steps: snapshot (`git archive <sha> | tar -x`), delete every entry named evals
# (any case, any depth), copy the working tree's skills/<skill>/evals/
# in, run scripts/check-eval-scaffolds.sh on the copied scaffolds (abort on
# failure, before any eval), then `claude plugin eval` on each side with the same
# flags, then scripts/check-eval-discovery.sh and scripts/eval-to-skill-creator.py
# on each result. Results (run.json, plugin eval's own results, adapter output)
# go to evals/results/evalbase-<timestamp>/ (gitignored); the snapshot is
# removed at exit. --keep-temp keeps plugin eval's scaffold dirs; their paths are
# printed at the end.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() { echo "usage: just evalbase <ref> <skill> [case-glob]   (<ref> must be a commit you trust; EVALBASE_RUNS=<n> to set runs)" >&2; exit 2; }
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
# Front matter only, no shell evaluation: prints
# "<tag-marker 0|1> <Write/Edit in allowed_tools 0|1> <keys not a one-line list, or ->".
# Front matter extracted exactly as plugin eval's case loader (claude 2.1.330) does:
# strip one leading U+FEFF, then /^---\s*\n([\s\S]*?)---\s*\n?/ with JavaScript \s,
# so the first --- anywhere after the opening line closes, even mid-line. Keys must
# start a line of that text; a trailing CR is stripped per line. Not UTF-8: refused.
classify() {
  python3 -I - "$1" <<'PY'
import re, sys
try:
    with open(sys.argv[1], "rb") as f:
        t = f.read().decode("utf-8")
except (OSError, UnicodeDecodeError):
    print("0 0 not-utf8,")
    sys.exit(0)
if t.startswith("\ufeff"):
    t = t[1:]
ws = r"[\t\n\v\f\r \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]"   # JavaScript \s
m = re.match(r"---" + ws + r"*\n([\s\S]*?)---" + ws + r"*\n?", t)
tw = aw = 0
bad = ""
for line in (m.group(1).split("\n") if m else []):
    if line.endswith("\r"):
        line = line[:-1]
    k = re.match(r"(tags|allowed_tools):", line)
    if not k:
        continue
    key = k.group(1)
    v = line[len(key) + 1:].lstrip(" \t").rstrip(" \t")
    if not (len(v) >= 2 and v.startswith("[") and v.endswith("]")):
        bad += key + ","
        continue
    for x in v[1:-1].split(","):
        x = x.strip(" \t")
        if key == "tags" and (x == "grant-write" or x.endswith("-grant-write") or x.endswith("-agent-write")):
            tw = 1
        if key == "allowed_tools" and x in ("Write", "Edit"):
            aw = 1
print(tw, aw, bad or "-")
PY
}
names=() n_grant=0 n_other=0 grant_names="" disagree="" unlisted=""
for d in "$EVALS"/*/; do
  name="$(basename "$d")"
  [ -f "$d/prompt.md" ] || continue
  if [ -n "$CASE" ]; then
    # shellcheck disable=SC2254  # the glob is the pattern on purpose (validated above)
    case "$name" in $CASE) ;; *) continue ;; esac
  fi
  names+=("$name")
  read -r tag_w tools_w bad_keys <<< "$(classify "$d/prompt.md")"
  if [ "$bad_keys" != - ]; then unlisted="$unlisted $name(${bad_keys%,})"; continue; fi
  if [ "$tag_w" != "$tools_w" ]; then disagree="$disagree $name"; continue; fi
  if [ "$tag_w" = 1 ]; then
    n_grant=$((n_grant + 1)) grant_names="$grant_names $name"
  else
    n_other=$((n_other + 1))
  fi
done
if [ "${#names[@]}" -eq 0 ]; then die2 "no case in skills/$SKILL/evals matches '${CASE:-*}'"; fi
if [ -n "$unlisted" ]; then
  die2 "front matter not a one-line [a, b] list in:$unlisted; cannot tell grant-write cases. Refusing."
fi
if [ -n "$disagree" ]; then
  die2 "write-marker tag and allowed_tools Write/Edit disagree for:$disagree (grant-write needs both); fix the case front matter. Refusing."
fi
# Jobs, one plugin eval invocation each: "g:<glob>" grants Write Edit, "o:<glob>"
# grants nothing; an empty glob means no --case. Never Bash. (See Grants above.)
JOBS=()
if [ "$n_grant" -gt 0 ] && [ "$n_other" -gt 0 ]; then
  re='^[A-Za-z0-9_][A-Za-z0-9_.-]*$'   # no * or ?, so --case=<name> matches only it
  for name in "${names[@]}"; do
    [[ $name =~ $re ]] || die2 "case name $name is not a plain name (want $re); give a case glob that selects only grant-write or only other cases"
    case "$grant_names " in *" $name "*) JOBS+=("g:$name") ;; *) JOBS+=("o:$name") ;; esac
  done
elif [ "$n_grant" -gt 0 ]; then
  JOBS=("g:$CASE")
else
  JOBS=("o:$CASE")
fi

# ── other checkouts under the working-tree plugin root ──────────────────────
nested=""
if [ -d "$REPO_ROOT/.worktrees" ] && [ -n "$(ls -A "$REPO_ROOT/.worktrees")" ]; then
  nested="$REPO_ROOT/.worktrees/"
else
  nested="$(find "$REPO_ROOT" -mindepth 2 -name .git -print 2>/dev/null | sed -n 1p)"
fi
if [ -n "$nested" ]; then
  die2 "$nested holds another checkout under $REPO_ROOT; plugin eval would also pick up its evals/ dirs (and run their scaffolds). Run just evalbase from a worktree that holds no other checkout."
fi

# ── symlinks in <ref> at or under the paths the snapshot steps touch ────────
touched_symlinks() {  # reads `git ls-tree -r -z` records; prints offending paths
  local entry path lc
  while IFS= read -r -d '' entry; do
    case "$entry" in 120000\ *) ;; *) continue ;; esac
    path="${entry#*$'\t'}"
    lc="$(printf '%s' "$path" | LC_ALL=C tr '[:upper:]' '[:lower:]')"
    case "$lc" in skills|skills/*|scripts|scripts/*|evals|evals/*) printf '%s\n' "$path" ;; esac
  done
}
links="$(git -C "$REPO_ROOT" ls-tree -r -z "$SHA" | touched_symlinks)" || die1 "git ls-tree $SHA failed"
if [ -n "$links" ]; then
  die2 "$REF holds a symlink under skills/, scripts/ or evals/ ($(printf '%s' "$links" | tr '\n' ' ' | sed 's/ $//')); the snapshot steps would follow it outside the snapshot. Refusing."
fi

# ── snapshot ────────────────────────────────────────────────────────────────
TMPROOT="${TMPDIR:-/tmp}"
SNAP="$(mktemp -d "${TMPROOT%/}/eval-baseline.XXXXXX")" || die1 "mktemp failed"
trap 'rm -rf "$SNAP"' EXIT
PLUGIN="$SNAP/plugin"
mkdir -p "$PLUGIN" "$SNAP/cwd" || die1 "cannot create $SNAP"
git -C "$REPO_ROOT" archive --format=tar "$SHA" | tar -x -f - -C "$PLUGIN" \
  || die1 "git archive $SHA failed"
# On disk, before any step below uses them: no symlink at or under the touched
# paths (catches a name the filesystem folds to skills, scripts or evals).
for p in skills scripts evals; do
  if [ -L "$PLUGIN/$p" ] || { [ -d "$PLUGIN/$p" ] && [ -n "$(find "$PLUGIN/$p" -type l -print | sed -n 1p)" ]; }; then
    die2 "the snapshot of $REF holds a symlink at or under $p/ on disk; the snapshot steps would follow it outside the snapshot. Refusing."
  fi
done
# Delete every entry named evals in the snapshot, in any letter case, at any
# depth, a dir or a symlink (5v8y3): the eval dirs plugin eval would discover by
# name. find does not follow symlinks, so nothing outside the snapshot is reached.
# Not covered: an evals tree reached through a symlinked dir with another name, or
# a manifest that points plugin eval elsewhere; <ref> must be trusted (Usage).
# A find that fails part-way may have missed one, so it stops the run.
find "$PLUGIN" -iname evals \( -type d -o -type l \) -prune -print0 > "$SNAP/evals.list" \
  || die1 "cannot list the evals entries in the snapshot"
while IFS= read -r -d '' d; do rm -rf "$d" || die1 "cannot delete ${d#"$PLUGIN"/} from the snapshot"; done \
  < "$SNAP/evals.list"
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
# --trust-plugin: a non-interactive run in a directory not yet trusted fails.
# Both plugin dirs are trusted only as far as their source is: the working tree,
# and a git archive of <ref>, which the usage requires to be a commit you trust.
FLAGS=(--scaffold --keep-temp --judge-model=opus --no-publish --trust-plugin "--tag=$SKILL")
if [ -n "$RUNS" ]; then FLAGS+=("--runs=$RUNS"); fi

run_side() {  # side plugin-dir; one invocation per job, results in <side>/<k>/
  local k=0 job out erc grant glob
  for job in "${JOBS[@]}"; do
    k=$((k + 1)) out="$RESULTS/$1/$k" grant=() glob=()
    case "$job" in g:*) grant=(--allow-tools Write Edit) ;; esac
    if [ -n "${job#?:}" ]; then glob=("--case=${job#?:}"); fi
    mkdir -p "$out" || return 1
    echo "== $1 [$k/${#JOBS[@]}]: claude plugin eval $2 ${grant[*]+${grant[*]} }${glob[*]+${glob[*]}}"
    # The cwd holds no copy of the plugin; stdin is closed so nothing can prompt.
    (cd "$SNAP/cwd" && claude plugin eval "$2" ${grant[@]+"${grant[@]}"} "${FLAGS[@]}" \
      ${glob[@]+"${glob[@]}"} "--output-dir=$out" "--json=$out/run.json" </dev/null)
    erc=$?
    echo "== $1 [$k/${#JOBS[@]}]: plugin eval exit $erc (below-threshold cases exit 1; the table shows them)"
    bash "$REPO_ROOT/scripts/check-eval-discovery.sh" "$out/run.json" "$REPO_ROOT" || return 1
    python3 -I "$REPO_ROOT/scripts/eval-to-skill-creator.py" "$out/run.json" --out "$out/skill-creator" || return 1
  done
}
run_side old "$PLUGIN" || die1 "old($SHORT) run failed; results so far in $RESULTS"
run_side new "$REPO_ROOT" || die1 "new(HEAD) run failed; results so far in $RESULTS"

# ── compare ─────────────────────────────────────────────────────────────────
python3 -I - "$RESULTS" "$PLUGIN" "$REPO_ROOT" "$SKILL" "$SHORT" "${#JOBS[@]}" "${names[@]}" <<'PY' || exit 1
import json, os, sys
results, old_root, new_root, skill, short, njobs = sys.argv[1:7]
want = sorted(sys.argv[7:])
errors, kept, sides = [], set(), {}
for side, root in (("old", old_root), ("new", new_root)):
    rates, side_errors = {}, []
    for k in range(1, int(njobs) + 1):
        with open(os.path.join(results, side, str(k), "run.json"), encoding="utf-8") as f:
            data = json.load(f)
        for c in data["cases"]:
            d = c["dir"]
            if os.path.isabs(d):
                d = os.path.relpath(os.path.realpath(d), os.path.realpath(root))
            if d != "skills/%s/evals/%s" % (skill, c["name"]):
                side_errors.append("%s: case outside skills/%s/evals: %s" % (side, skill, d))
                continue
            if c["name"] in rates:
                side_errors.append("%s: case %s ran in more than one invocation" % (side, c["name"]))
                continue
            arms = c.get("arms") or {}
            runs = arms.get("with") or []
            rates[c["name"]] = (sum(1 for r in runs if r.get("passed") is True), len(runs))
            for arm in arms.values():
                for r in arm or []:
                    tp = r.get("tracePath")
                    if isinstance(tp, str) and os.path.isabs(tp):
                        kept.add(os.path.dirname(os.path.dirname(tp)))
    if sorted(rates) != want and not side_errors:
        side_errors.append("%s: ran %s, expected %s" % (side, sorted(rates), want))
    errors += side_errors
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
    for k in range(1, int(njobs) + 1):
        d = os.path.join(results, side, str(k))
        print("  %s:  %s  adapter: %s" % (side, os.path.join(d, "run.json"), os.path.join(d, "skill-creator")))
print("kept temp dirs (--keep-temp):")
for k in sorted(kept) or ["(none recorded)"]:
    print("  " + k)
PY
echo "snapshot $SNAP is removed at exit"
