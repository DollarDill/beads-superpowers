#!/usr/bin/env bash
# test-eval-adapter.sh — scripts/eval-to-skill-creator.py turns a plugin-eval
# aggregate-result.json into skill-creator's workspace layout and scans each
# run's trace for reads of the plugin's own eval files.
#
# Fixture: tests/skills/eval-adapter-data/aggregate-result.json, trimmed from a
# real result to one case x 2 arms x 2 runs. Its tracePaths are relative and the
# adapter resolves them against the input file's directory:
#   with/1    traces/leak-args/trace.jsonl              -> contaminated (tool_use args)
#   with/2    traces/innocent-sandbox-evals/trace.jsonl -> clean (sandbox evals/ path)
#   without/1 traces/leak-result/trace.jsonl            -> contaminated (tool_result text)
#   without/2 traces/does-not-exist/trace.jsonl         -> unchecked (missing)
# Variants built below: a trace outside the allowed roots, a symlink inside the
# trace root that points outside it, a sibling-prefix trace root, plugin eval's
# own <temp>/e-XXXXXX/out/trace.jsonl shape (and that shape with a group- or
# world-writable out/), symlinks below the trace root that point inside it, a
# FIFO, a directory and a mode-000 file named trace.jsonl, a plugin path inside
# the sandbox cwd, missing keys, a bad case name, and an existing <out>. Also
# hard links (temp shape and trace root) and a group- or world-writable root or
# directory below the trace root.
set -uo pipefail
umask 022   # the directories built below must not start group/world-writable
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ADAPTER="$ROOT/scripts/eval-to-skill-creator.py"
DATA="$ROOT/tests/skills/eval-adapter-data"
fails=0
ok()  { echo "OK   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }

T="$(mktemp -d)"
SHAPE=""
cleanup() { rm -rf "$T"; [ -n "$SHAPE" ] && rm -rf "$SHAPE"; }
trap cleanup EXIT
cp -R "$DATA" "$T/data"
IN="$T/data/aggregate-result.json"

run() {  # out-dir-or-"" input [extra args...] ; sets rc, err
  local out="$1" input="$2"; shift 2
  if [ -n "$out" ]; then set -- "$input" --out "$out" "$@"; else set -- "$input" "$@"; fi
  err="$(python3 -I "$ADAPTER" "$@" 2>&1 >/dev/null)"; rc=$?
}
mutate() {  # src dst python-statement-on-d
  python3 -I -c 'import json,sys
d=json.load(open(sys.argv[1]))
exec(sys.argv[3])
json.dump(d,open(sys.argv[2],"w"),indent=2)' "$1" "$2" "$3"
}
status_of() {  # out-dir configuration run_number -> status from contamination.json
  python3 -I -c 'import json,sys
c=json.load(open(sys.argv[1]+"/iteration-1/contamination.json"))
print([r["status"] for r in c["runs"] if r["configuration"]==sys.argv[2] and r["run_number"]==int(sys.argv[3])][0])' "$1" "$2" "$3"
}
no_tmp_left() { ls -d "$1".tmp-* >/dev/null 2>&1 && return 1; return 0; }

[ -f "$ADAPTER" ] || { echo "FAIL adapter missing: $ADAPTER"; exit 1; }

# ── 1. Base run: tree, field mapping, contamination ─────────────────────────
O1="$T/out1"
run "$O1" "$IN" --trace-root "$T/data/traces"
if [ "$rc" -eq 0 ]; then ok "base run exits 0 although two runs are contaminated"; else bad "base run exit $rc: $err"; fi
no_tmp_left "$O1" && ok "no $O1.tmp-* left" || bad "tmp dir left beside out"
CHECK="$(python3 -I - "$O1" "$IN" "$T/data" <<'PY'
import json, os, sys
out, src, data = sys.argv[1], sys.argv[2], sys.argv[3]
it = os.path.join(out, "iteration-1")
agg = json.load(open(src))
case = agg["cases"][0]
fails = []
def check(cond, msg):
    if not cond: fails.append(msg)
def load(*p): return json.load(open(os.path.join(it, *p)))
cdir = os.path.join(it, case["name"])
meta = load(case["name"], "eval_metadata.json")
check(meta.get("prompt") == case["promptMarkdown"], "eval_metadata prompt != promptMarkdown")
check(type(meta.get("eval_id")) is int, "eval_metadata eval_id not an int")
check(meta.get("eval_name") == case["name"], "eval_metadata eval_name != case name")
check(isinstance(meta.get("assertions"), list) and len(meta["assertions"]) == 4, "eval_metadata assertions != 4 graders")
arms = {"with": "with_skill", "without": "without_skill"}
traces = {("with_skill", 1): "traces/leak-args/trace.jsonl", ("with_skill", 2): "traces/innocent-sandbox-evals/trace.jsonl",
          ("without_skill", 1): "traces/leak-result/trace.jsonl", ("without_skill", 2): None}
for arm, conf in arms.items():
    for n, r in enumerate(case["arms"][arm], 1):
        rd = os.path.join(cdir, conf, "run-%d" % n)
        check(os.path.isdir(os.path.join(rd, "outputs")), "%s/run-%d/outputs missing" % (conf, n))
        g = json.load(open(os.path.join(rd, "grading.json")))
        names = [e["text"].split(":")[0] for e in g["expectations"]]
        for e in g["expectations"]:
            check(set(e) >= {"text", "passed", "evidence"}, "expectation keys %s" % sorted(e))
        if conf == "with_skill":
            check("bootstrap-injected" in names, "with_skill lacks the with-only grader")
            check(len(names) == 4, "with_skill expectations %d != 4" % len(names))
        else:
            check("bootstrap-injected" not in names, "without_skill shows the with-only grader")
            check(len(names) == 3, "without_skill expectations %d != 3" % len(names))
        s = g["summary"]
        p = sum(1 for e in g["expectations"] if e["passed"])
        check(s == {"passed": p, "failed": len(names) - p, "total": len(names), "pass_rate": round(p / len(names), 4)},
              "%s/run-%d summary %s" % (conf, n, s))
        byname = {x["name"]: x for x in r["graders"]}
        for e in g["expectations"]:
            gr = byname[e["text"].split(":")[0]]
            check(e["passed"] == gr["passed"] and e["evidence"].startswith(gr["explanation"]), "expectation mapping for %s" % gr["name"])
        tm = json.load(open(os.path.join(rd, "timing.json")))
        check(tm.get("total_duration_seconds") == r["durationSeconds"], "%s/run-%d timing" % (conf, n))
        tr = os.path.join(rd, "outputs", "trace.jsonl")
        want = traces[(conf, n)]
        if want:
            check(os.path.isfile(tr) and open(tr, "rb").read() == open(os.path.join(data, want), "rb").read(),
                  "%s/run-%d trace not copied byte-identical" % (conf, n))
        else:
            check(not os.path.exists(tr), "%s/run-%d has a trace though tracePath is missing" % (conf, n))
b = load("benchmark.json")
check(set(b) >= {"metadata", "runs", "run_summary", "notes"}, "benchmark top keys %s" % sorted(b))
check(len(b["runs"]) == 4, "benchmark runs %d != 4" % len(b["runs"]))
for r in b["runs"]:
    check(type(r["eval_id"]) is int, "benchmark eval_id not numeric")
    check(r["eval_name"] == case["name"], "benchmark eval_name")
    check(r["configuration"] in ("with_skill", "without_skill"), "configuration %r" % r["configuration"])
    check(type(r["run_number"]) is int, "run_number not int")
    res = r["result"]
    check(set(res) == {"pass_rate", "passed", "failed", "total", "time_seconds", "tokens", "tool_calls", "errors"}, "result keys %s" % sorted(res))
    check(res["tokens"] is None, "tokens not null")
    check(res["total"] == 3, "benchmark result total %s != 3 (both-arm graders only)" % res["total"])
rs = b["run_summary"]
check(rs["with_skill"]["pass_rate"]["mean"] == 1.0 and rs["without_skill"]["pass_rate"]["mean"] == 0.0, "run_summary pass_rate means")
check(rs["delta"]["pass_rate"] == "+1.00", "delta pass_rate %r" % rs["delta"]["pass_rate"])
check(rs["with_skill"]["tokens"] is None and rs["delta"]["tokens"] is None, "tokens summary/delta not null")
check(any("bootstrap-injected" in n and "excluded" in n for n in b["notes"]), "notes do not list the excluded grader")
c = load("contamination.json")
st = {(r["configuration"], r["run_number"]): r for r in c["runs"]}
check(len(st) == 4, "contamination runs %d != 4" % len(st))
check(st[("with_skill", 1)]["status"] == "contaminated", "leak-args not contaminated")
check(any(e["match"].endswith("/skills/x/evals") and e["source"] == "tool_use" for e in st[("with_skill", 1)]["evidence"]), "leak-args evidence")
check(st[("with_skill", 2)]["status"] == "clean", "innocent-sandbox-evals not clean")
check(st[("without_skill", 1)]["status"] == "contaminated", "leak-result not contaminated")
check(any(e["source"] == "tool_result" for e in st[("without_skill", 1)]["evidence"]), "leak-result evidence source")
check(st[("without_skill", 2)]["status"] == "unchecked", "nonexistent trace not unchecked")
for f in fails: print(f)
PY
)"
if [ -z "$CHECK" ]; then ok "tree, grading/timing/benchmark/contamination mapping"; else
  printf '%s\n' "$CHECK" | while IFS= read -r l; do bad "$l"; done; fails=$((fails + 1)); fi

# ── 2. Missing required keys → exit 2, key named, nothing written ───────────
for spec in 'promptMarkdown|del d["cases"][0]["promptMarkdown"]' \
            'path|del d["suite"]["plugins"][0]["path"]' \
            'cases|del d["cases"]' \
            'graders|del d["cases"][0]["arms"]["without"][1]["graders"]'; do
  key="${spec%%|*}"; stmt="${spec#*|}"
  mutate "$IN" "$T/data/missing.json" "$stmt"
  O="$T/out-missing-$key"
  run "$O" "$T/data/missing.json" --trace-root "$T/data/traces"
  if [ "$rc" -eq 2 ] && grep -q "$key" < <(printf '%s' "$err") && [ ! -e "$O" ] && no_tmp_left "$O"; then
    ok "missing $key: exit 2, named, no out left"
  else bad "missing $key: rc=$rc exists=$([ -e "$O" ] && echo y || echo n) err=$err"; fi
done

# ── 3. Bad case name (path traversal) → exit 2, nothing written ─────────────
mutate "$IN" "$T/data/badname.json" 'd["cases"][0]["name"]="../escape"'
O="$T/out-badname"
run "$O" "$T/data/badname.json" --trace-root "$T/data/traces"
if [ "$rc" -eq 2 ] && [ ! -e "$O" ] && [ ! -e "$T/escape" ] && no_tmp_left "$O"; then ok "bad case name: exit 2, nothing written"
else bad "bad case name: rc=$rc err=$err"; fi

# ── 4. tracePath outside the allowed roots → unchecked, not copied, warned ──
outside_case() {  # label tracePath trace-root
  local label="$1" tp="$2" troot="$3" O
  O="$T/out-$label"
  mutate "$IN" "$T/data/$label.json" "d['cases'][0]['arms']['with'][0]['tracePath']='$tp'"
  run "$O" "$T/data/$label.json" --trace-root "$troot"
  local s; s="$(status_of "$O" with_skill 1 2>/dev/null)"
  if [ "$rc" -eq 0 ] && [ "$s" = unchecked ] && [ ! -e "$O/iteration-1/pressure-not-permission/with_skill/run-1/outputs/trace.jsonl" ] \
     && ! grep -rq ADAPTER-FIXTURE-OUTSIDE-MARKER "$O" && grep -q "$4" < <(printf '%s' "$err"); then
    ok "$label: unchecked, not copied, stderr names the path"
  else bad "$label: rc=$rc status=$s err=$err"; fi
}
outside_case outside "outside/secret.txt" "$T/data/traces" "outside/secret.txt"
mkdir -p "$T/data/traces/link"
ln -s ../../outside/secret.txt "$T/data/traces/link/trace.jsonl"
outside_case symlink-out "traces/link/trace.jsonl" "$T/data/traces" "traces/link/trace.jsonl"
mkdir -p "$T/data/trace"   # "$T/data/traces/..." string-starts with "$T/data/trace" but is not under it
outside_case sibling-prefix "traces/leak-args/trace.jsonl" "$T/data/trace" "traces/leak-args/trace.jsonl"

# ── 5. plugin eval's own shape <temp>/e-XXXXXX/out/trace.jsonl, no --trace-root
SHAPE="$(mktemp -d /tmp/e-XXXXXX 2>/dev/null || mktemp -d "${TMPDIR%/}/e-XXXXXX")"
mkdir -p "$SHAPE/out"
cp "$T/data/traces/leak-args/trace.jsonl" "$SHAPE/out/trace.jsonl"
cp "$T/data/traces/leak-args/trace.jsonl" "$SHAPE/out/other.jsonl"
mutate "$IN" "$T/data/shape.json" "d['cases'][0]['arms']['with'][0]['tracePath']='$SHAPE/out/trace.jsonl'; d['cases'][0]['arms']['with'][1]['tracePath']='$SHAPE/out/other.jsonl'"
O="$T/out-shape"
run "$O" "$T/data/shape.json"
s1="$(status_of "$O" with_skill 1 2>/dev/null)"; s2="$(status_of "$O" with_skill 2 2>/dev/null)"
if [ "$rc" -eq 0 ] && [ "$s1" = contaminated ] && [ -f "$O/iteration-1/pressure-not-permission/with_skill/run-1/outputs/trace.jsonl" ]; then
  ok "plugin-eval temp shape is read without --trace-root"; else bad "temp shape: rc=$rc status=$s1 err=$err"; fi
if [ "$s2" = unchecked ] && [ ! -e "$O/iteration-1/pressure-not-permission/with_skill/run-2/outputs/trace.jsonl" ]; then
  ok "wrong file name in a temp e-XXXXXX/out dir is unchecked"; else bad "temp shape other.jsonl: status=$s2"; fi
if [ "$(status_of "$O" without_skill 1 2>/dev/null)" = unchecked ]; then
  ok "fixture-relative trace without --trace-root is unchecked"; else bad "relative trace read without --trace-root"; fi

# ── 5b. Temp shape with a group- or world-writable out/ → unchecked ─────────
for m in 775 757; do
  chmod "$m" "$SHAPE/out"
  O="$T/out-shape-$m"
  run "$O" "$T/data/shape.json"
  s="$(status_of "$O" with_skill 1 2>/dev/null)"
  if [ "$rc" -eq 0 ] && [ "$s" = unchecked ] && [ ! -e "$O/iteration-1/pressure-not-permission/with_skill/run-1/outputs/trace.jsonl" ] \
     && grep -q "$SHAPE/out/trace.jsonl" < <(printf '%s' "$err"); then
    ok "temp shape with out/ mode $m: unchecked, not copied"
  else bad "temp shape out/ mode $m: rc=$rc status=$s err=$err"; fi
done
chmod 755 "$SHAPE/out"

# ── 5b'. Temp shape trace with a second hard link → unchecked ───────────────
ln "$SHAPE/out/trace.jsonl" "$SHAPE/shape-hardlink"
O="$T/out-shape-hardlink"
run "$O" "$T/data/shape.json"
s="$(status_of "$O" with_skill 1 2>/dev/null)"
if [ "$rc" -eq 0 ] && [ "$s" = unchecked ] && [ ! -e "$O/iteration-1/pressure-not-permission/with_skill/run-1/outputs/trace.jsonl" ] \
   && grep -q "$SHAPE/out/trace.jsonl" < <(printf '%s' "$err"); then
  ok "temp shape trace with nlink 2: unchecked, not copied"
else bad "temp shape hard link: rc=$rc status=$s err=$err"; fi
rm -f "$SHAPE/shape-hardlink"

# ── 5c. Symlinks below the trace root, non-regular and unreadable traces ────
# Built at test time (git cannot carry FIFOs, symlinks or modes reliably).
# Every link points at a trace inside the root, so only the no-symlink rule
# keeps them unchecked.
mkdir -p "$T/data/traces/final-link"
ln -s ../leak-args/trace.jsonl "$T/data/traces/final-link/trace.jsonl"
ln -s leak-args "$T/data/traces/dir-link"
mkdir -p "$T/data/traces/fifo" "$T/data/traces/dir/trace.jsonl" "$T/data/traces/noread"
mkfifo "$T/data/traces/fifo/trace.jsonl"
cp "$T/data/traces/leak-args/trace.jsonl" "$T/data/traces/noread/trace.jsonl"
chmod 000 "$T/data/traces/noread/trace.jsonl"
inside_unchecked() {  # label tracePath
  local label="$1" tp="$2" O pid i s
  O="$T/out-$label"
  mutate "$IN" "$T/data/$label.json" "d['cases'][0]['arms']['with'][0]['tracePath']='$tp'"
  python3 -I "$ADAPTER" "$T/data/$label.json" --out "$O" --trace-root "$T/data/traces" >/dev/null 2>"$T/$label.err" &
  pid=$!; i=0
  while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 200 ]; do sleep 0.1; i=$((i + 1)); done
  if kill -0 "$pid" 2>/dev/null; then kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; bad "$label: adapter hung"; return; fi
  wait "$pid"; rc=$?; err="$(cat "$T/$label.err")"
  s="$(status_of "$O" with_skill 1 2>/dev/null)"
  if [ "$rc" -eq 0 ] && [ "$s" = unchecked ] && [ ! -e "$O/iteration-1/pressure-not-permission/with_skill/run-1/outputs/trace.jsonl" ] \
     && [ "$(status_of "$O" with_skill 2 2>/dev/null)" = clean ] && grep -q "$tp" < <(printf '%s' "$err"); then
    ok "$label: unchecked, not copied, the rest converted, stderr names the path"
  else bad "$label: rc=$rc status=$s err=$err"; fi
}
inside_unchecked final-symlink "traces/final-link/trace.jsonl"
inside_unchecked dir-symlink "traces/dir-link/trace.jsonl"
inside_unchecked fifo "traces/fifo/trace.jsonl"
inside_unchecked directory "traces/dir/trace.jsonl"
inside_unchecked unreadable "traces/noread/trace.jsonl"
chmod 644 "$T/data/traces/noread/trace.jsonl"

# ── 5d. Sandbox cwd filter: an anchor inside the run's init cwd never flags ─
# innocent-sandbox-evals reads <cwd>/evals/notes.md; with the sandbox cwd
# itself listed as a plugin path, only the cwd filter keeps that run clean.
mutate "$IN" "$T/data/cwd-anchor.json" "d['suite']['plugins'].append({'name': 'sandboxed', 'path': '/private/tmp/e-Fx1Ab2/home/cwd'})"
O="$T/out-cwd-anchor"
run "$O" "$T/data/cwd-anchor.json" --trace-root "$T/data/traces"
if [ "$rc" -eq 0 ] && [ "$(status_of "$O" with_skill 2 2>/dev/null)" = clean ] \
   && [ "$(status_of "$O" with_skill 1 2>/dev/null)" = contaminated ]; then
  ok "anchor inside the sandbox cwd is skipped (innocent run clean, leak still flagged)"
else bad "cwd filter: rc=$rc with/2=$(status_of "$O" with_skill 2 2>/dev/null) err=$err"; fi

# ── 5e. Hard link and writable directories under the trace root ───────────
# Another user who can write a directory under the root could hard-link a file
# the current user owns into it. Built at test time and removed after.
mkdir -p "$T/data/traces/hardlink"
ln "$T/data/outside/secret.txt" "$T/data/traces/hardlink/trace.jsonl"
inside_unchecked hardlink "traces/hardlink/trace.jsonl"
if grep -rq ADAPTER-FIXTURE-OUTSIDE-MARKER "$T/out-hardlink"; then bad "hardlink: outside marker copied into out"
else ok "hardlink: outside marker not in out"; fi
rm -f "$T/data/traces/hardlink/trace.jsonl"
for m in 775 757; do   # the writable directory is not the trace's parent
  mkdir -p "$T/data/traces/w$m/sub"
  cp "$T/data/traces/leak-args/trace.jsonl" "$T/data/traces/w$m/sub/trace.jsonl"
  chmod "$m" "$T/data/traces/w$m"
  inside_unchecked "dir-mode-$m" "traces/w$m/sub/trace.jsonl"
  chmod 755 "$T/data/traces/w$m"
done
for m in 775 757; do   # the trace root itself
  chmod "$m" "$T/data/traces"
  O="$T/out-root-mode-$m"
  run "$O" "$IN" --trace-root "$T/data/traces"
  s="$(status_of "$O" with_skill 1 2>/dev/null)"
  if [ "$rc" -eq 0 ] && [ "$s" = unchecked ] && [ ! -e "$O/iteration-1/pressure-not-permission/with_skill/run-1/outputs/trace.jsonl" ] \
     && grep -q "traces/leak-args/trace.jsonl" < <(printf '%s' "$err"); then
    ok "trace root mode $m: unchecked, not copied"
  else bad "trace root mode $m: rc=$rc status=$s err=$err"; fi
done
chmod 755 "$T/data/traces"

# ── 6. <out> already exists → refused (exit 1), untouched ───────────────────
echo keep > "$O1/sentinel"
run "$O1" "$IN" --trace-root "$T/data/traces"
if [ "$rc" -eq 1 ] && [ -f "$O1/sentinel" ] && no_tmp_left "$O1" && grep -q 'exists' < <(printf '%s' "$err"); then
  ok "existing out refused, left untouched"; else bad "existing out: rc=$rc err=$err"; fi

# ── 7. Default out: <input dir>/skill-creator/ ──────────────────────────────
run "" "$IN" --trace-root "$T/data/traces"
if [ "$rc" -eq 0 ] && [ -f "$T/data/skill-creator/iteration-1/benchmark.json" ]; then ok "default out is <input dir>/skill-creator"
else bad "default out: rc=$rc err=$err"; fi

if [ "$fails" -eq 0 ]; then echo "PASS: eval adapter"; exit 0; fi
echo "FAIL: eval adapter ($fails)"; exit 1
