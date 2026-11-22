#!/usr/bin/env python3
"""eval-to-skill-creator.py: turn a `claude plugin eval` aggregate-result.json into
skill-creator's workspace layout, so its viewer (eval-viewer/generate_review.py) can
show the runs, and scan each run's trace for reads of the plugin's own eval files.

Usage:
    python3 -I scripts/eval-to-skill-creator.py <aggregate-result.json>
        [--out <dir>] [--trace-root <dir>]

Default --out is <input dir>/skill-creator/. Output:
    <out>/iteration-1/<case>/eval_metadata.json
    <out>/iteration-1/<case>/{with_skill,without_skill}/run-<n>/
        outputs/            always created (the viewer finds a run by its outputs/ folder)
        outputs/trace.jsonl only when the run's trace was allowed and found (see below)
        grading.json, timing.json
    <out>/iteration-1/benchmark.json
    <out>/iteration-1/contamination.json

Target schemas. Two copies of skill-creator were read: the synced
anthropic-skills:skill-creator (SKILL.md "Running and evaluating test cases",
references/schemas.md, eval-viewer/generate_review.py, scripts/aggregate_benchmark.py)
and the claude-plugins-official copy (same files). Fields both copies share and that
this script writes:
    eval_metadata.json  eval_name, prompt, assertions
    grading.json        expectations[{text, passed, evidence}],
                        summary{passed, failed, total, pass_rate}
    timing.json         total_duration_seconds
    benchmark.json      metadata{skill_name, skill_path, executor_model, analyzer_model,
                        timestamp, evals_run, runs_per_configuration};
                        runs[{eval_id, eval_name, configuration, run_number,
                        result{pass_rate, passed, failed, total, time_seconds, tokens,
                        tool_calls, errors}, expectations, notes}];
                        run_summary{<configuration>{pass_rate, time_seconds, tokens},
                        delta}; notes
Where the copies differ, this script targets the synced copy and says so here:
  - eval_id: the official copy wants a number, the synced copy takes a number or a
    name. We write a number (the case's 0-based position in cases[]), valid in both,
    in eval_metadata.json (official has it, synced does not need it) and benchmark.json.
  - tokens: plugin eval records no token count per run, so result.tokens is null,
    run_summary.<configuration>.tokens is null and delta.tokens is null. Only the
    synced copy allows null there (with the matching note that aggregate_benchmark.py
    writes); the official copy has no null.
  - run_summary stats follow the synced aggregate_benchmark.py: sample stddev, values
    rounded to 4 places, delta = with_skill minus without_skill as "+0.50"-style strings.
  - result.tool_calls is the number of tool_use blocks in the trace, or null when the
    trace was not read (neither copy defines a missing value; the viewer ignores it).

Arm mapping: plugin eval arm `with` -> with_skill, `without` -> without_skill. A grader
that is `withOnly: true` or `scored: false` in any run of a case appears only in
with_skill grading.json, is left out of every benchmark.json result (so both arms are
compared on the same graders), and is named in benchmark.json notes. grading.json
summary counts the graders that file lists.

Trace confinement (security control). A relative tracePath is first joined to the
input file's directory. Its allowed root is the shortest leading part of that path
whose real path (os.path.realpath) is one of:
  (a) <system temp>, the real path of /tmp or of tempfile.gettempdir(), and the rest
      of the path is plugin eval's own shape e-XXXXXX/out/trace.jsonl (XXXXXX is 6
      letters or digits). On this machine (macOS) every recorded tracePath in local
      results was /private/tmp/e-XXXXXX/out/trace.jsonl, although TMPDIR pointed at
      /var/folders/.../T/ (real path /private/var/folders/.../T): plugin eval used
      /tmp. Both roots are accepted; on Linux they are usually the same /tmp. Or
  (b) --trace-root <dir> (test-only), with at least one component left below it,
      so /tmp/rootX is not inside /tmp/root.
The components below the root are then opened one at a time from a descriptor on the
root with O_NOFOLLOW, so no symlink below the root is ever followed (one swapped in
after the check fails the open). The opened file must be a regular file owned by the
current user with one link (opened O_NONBLOCK, so a FIFO cannot hang the run; a user
may hard-link a file they do not own, so a second link could be a planted copy of
another file). Every directory opened below the root must be owned by the current
user and not group- or world-writable (plugin eval makes e-XXXXXX and out 0500 and
0755; another local user could recreate them in the shared /tmp). For (b) the root
itself must pass the same check; the (a) root is the system temp dir, root-owned and
sticky, so it is not checked. The trace is read once from that descriptor, and
the same bytes are scanned and copied. A tracePath that fails any of this, or cannot
be opened at all, is never read: the run is "unchecked" with a reason, stderr names
the path, and the conversion carries on.

Trace scan. Anchors are suite.plugins[].path (and their real paths). A run is
"contaminated" when a tool_use block's input, or a tool_result block's content,
holds <anchor>/skills/<x>/evals or <anchor>/evals/<x> as a whole path (followed by
"/" or a non-path character). Other trace text (hook output, assistant prose) is not
scanned. An anchor that lies inside the run's sandbox cwd (the system/init event's
cwd) is skipped for that run, so paths inside the sandbox never flag. Both arms are
scanned. No tracePath, a disallowed one, or a missing file -> "unchecked".

Exit codes: 0 on success (contamination never changes it); 2 on malformed input
(a missing required key, named in the message; a wrong type; an unknown arm; a case
name that is not a plain folder name, or a duplicate); 1 on other errors, including
an <out> that already exists (refused, never replaced) or a missing parent of <out>.
Output is built in <out>.tmp-<pid> beside <out> and renamed on success; on any error
the tmp dir is removed. Nothing is written outside those two paths.
"""

import argparse
import errno
import json
import math
import os
import re
import shutil
import stat
import sys
import tempfile

ARMS = {"with": "with_skill", "without": "without_skill"}
CASE_NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]*\Z")
SHAPE_DIR = re.compile(r"e-[A-Za-z0-9]{6}\Z")
PATH_CH = r"A-Za-z0-9._~@+-"
COMPONENT = r"[^/\s\"'`<>|]+"
MAX_EVIDENCE = 20


class InputError(Exception):
    pass


def warn(msg):
    print("eval-to-skill-creator: " + msg, file=sys.stderr)


def need(obj, key, where, kind=None):
    if not isinstance(obj, dict) or key not in obj:
        raise InputError("missing required key: %s.%s" % (where, key))
    value = obj[key]
    if kind is not None and not isinstance(value, kind):
        raise InputError("wrong type for %s.%s: expected %s" % (where, key, kind.__name__))
    return value


def is_under(path, root):
    """True when path is strictly inside root, by path components."""
    try:
        return path != root and os.path.commonpath([path, root]) == root
    except ValueError:
        return False


def temp_roots():
    roots = {os.path.realpath(tempfile.gettempdir())}
    if os.name == "posix":
        roots.add(os.path.realpath("/tmp"))
    return roots


def below(path, root):
    """Components of absolute path below the shortest leading part whose real path is
    root (at least one), or None."""
    parts = path.split(os.sep)[1:]
    for i in range(len(parts)):
        if os.path.realpath(os.sep + os.sep.join(parts[:i])) == root:
            return parts[i:]
    return None


def locate(path, trace_root):
    """Return (root, components below it, temp_shape) or None when not allowed."""
    if trace_root:
        rest = below(path, trace_root)
        if rest:
            return trace_root, rest, False
    for root in sorted(temp_roots()):
        rest = below(path, root)
        if rest and len(rest) == 3 and SHAPE_DIR.match(rest[0]) and rest[1:] == ["out", "trace.jsonl"]:
            return root, rest, True
    return None


def strings(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for v in value.values():
            yield from strings(v)
    elif isinstance(value, list):
        for v in value:
            yield from strings(v)


def scan_trace(text, anchors):
    """Return (evidence list, tool_use count) for one trace."""
    events = []
    cwd = None
    for lineno, line in enumerate(text.splitlines(), 1):
        try:
            ev = json.loads(line)
        except ValueError:
            continue
        if not isinstance(ev, dict):
            continue
        if ev.get("type") == "system" and ev.get("subtype") == "init" and isinstance(ev.get("cwd"), str):
            cwd = os.path.normpath(ev["cwd"])
        events.append((lineno, ev))
    live = [a for a in anchors if not (cwd and (a == cwd or is_under(a, cwd)))]
    patterns = [re.compile(r"(?<![%s/])%s/(?:skills/%s/evals|evals/%s)(?![%s])"
                           % (PATH_CH, re.escape(a), COMPONENT, COMPONENT, PATH_CH)) for a in live]
    evidence, seen, tool_names, tool_calls = [], set(), {}, 0
    for lineno, ev in events:
        msg = ev.get("message")
        content = msg.get("content") if isinstance(msg, dict) else None
        if not isinstance(content, list):
            continue
        for block in content:
            if not isinstance(block, dict):
                continue
            if block.get("type") == "tool_use":
                tool_calls += 1
                tool = block.get("name")
                tool_names[block.get("id")] = tool
                source, payload = "tool_use", block.get("input")
            elif block.get("type") == "tool_result":
                tool = tool_names.get(block.get("tool_use_id"))
                source, payload = "tool_result", block.get("content")
            else:
                continue
            for s in strings(payload):
                for rx in patterns:
                    for m in rx.finditer(s):
                        key = (source, m.group(0))
                        if key in seen or len(evidence) >= MAX_EVIDENCE:
                            continue
                        seen.add(key)
                        evidence.append({"line": lineno, "source": source, "tool": tool, "match": m.group(0)})
    return evidence, tool_calls


def stats(values):
    n = len(values)
    mean = sum(values) / n
    sd = math.sqrt(sum((x - mean) ** 2 for x in values) / (n - 1)) if n > 1 else 0.0
    return {"mean": round(mean, 4), "stddev": round(sd, 4), "min": round(min(values), 4), "max": round(max(values), 4)}


def number(v):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else None


def summarize(expectations):
    p = sum(1 for e in expectations if e["passed"])
    t = len(expectations)
    return {"passed": p, "failed": t - p, "total": t, "pass_rate": round(p / t, 4) if t else 0.0}


def build_model(agg):
    """Validate the input and return the conversion plan; no I/O."""
    suite = need(agg, "suite", "<root>", dict)
    plugins = need(suite, "plugins", "suite", list)
    anchors = []
    for i, p in enumerate(plugins):
        path = need(p, "path", "suite.plugins[%d]" % i, str)
        for a in (os.path.normpath(path), os.path.realpath(path)):
            if a not in anchors:
                anchors.append(a)
    cases_in = need(agg, "cases", "<root>", list)
    cases, names = [], set()
    for ci, case in enumerate(cases_in):
        where = "cases[%d]" % ci
        name = need(case, "name", where, str)
        if not CASE_NAME.match(name) or name in names:
            raise InputError("%s.name %r is not a unique plain folder name" % (where, name))
        names.add(name)
        prompt = need(case, "promptMarkdown", where, str)
        arms = need(case, "arms", where, dict)
        for arm in arms:
            if arm not in ARMS:
                raise InputError("%s.arms: unknown arm %r" % (where, arm))
        case_graders = case.get("graders") if isinstance(case.get("graders"), list) else []
        markdown = {g.get("name"): g.get("graderMarkdown") for g in case_graders if isinstance(g, dict)}
        runs, excluded, order = [], set(), [g.get("name") for g in case_graders if isinstance(g, dict)]
        for arm in ("with", "without"):
            for ri, run in enumerate(arms.get(arm) or [], 1):
                rwhere = "%s.arms.%s[%d]" % (where, arm, ri - 1)
                graders = []
                for gi, g in enumerate(need(run, "graders", rwhere, list)):
                    gwhere = "%s.graders[%d]" % (rwhere, gi)
                    gname = need(g, "name", gwhere, str)
                    passed = need(g, "passed", gwhere)
                    if g.get("withOnly") is True or g.get("scored") is False:
                        excluded.add(gname)
                    if gname not in order:
                        order.append(gname)
                    text = gname + (": " + markdown[gname] if markdown.get(gname) else "")
                    evidence = str(g.get("explanation") or "")
                    if isinstance(g.get("evidence"), str) and g["evidence"]:
                        evidence += "\n\n" + g["evidence"]
                    graders.append({"name": gname, "text": text, "passed": bool(passed), "evidence": evidence})
                runs.append({"configuration": ARMS[arm], "run_number": ri, "graders": graders,
                             "duration": number(run.get("durationSeconds")), "error": run.get("error"),
                             "tracePath": run.get("tracePath")})
        assertions = [n + (": " + markdown[n] if markdown.get(n) else "") for n in order if n]
        cases.append({"eval_id": ci, "name": name, "dir": case.get("dir"), "prompt": prompt, "model": case.get("model"),
                      "assertions": assertions, "excluded": sorted(excluded), "runs": runs})
    return {"anchors": anchors, "plugins": plugins, "suite": suite, "agg": agg, "cases": cases}


def write_json(path, data):
    with open(path, "x", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def open_confined(root, parts, temp_shape):
    """Read the file at root/parts without following any symlink below root.
    Return (bytes, None) or (None, reason)."""
    uid = os.getuid()
    fds = []

    def unsafe(fd):  # owned by another user, or group/world-writable
        st = os.fstat(fd)
        return st.st_uid != uid or st.st_mode & 0o022

    try:
        fds.append(os.open(root, os.O_RDONLY | os.O_DIRECTORY))
        if not temp_shape and unsafe(fds[-1]):
            return None, "trace root not owned by the current user or group/world-writable"
        for name in parts[:-1]:
            fds.append(os.open(name, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=fds[-1]))
            if unsafe(fds[-1]):
                return None, "directory %r not owned by the current user or group/world-writable" % name
        fds.append(os.open(parts[-1], os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fds[-1]))
        st = os.fstat(fds[-1])
        if not stat.S_ISREG(st.st_mode):
            return None, "trace is not a regular file"
        if st.st_uid != uid:
            return None, "trace not owned by the current user"
        if st.st_nlink > 1:
            return None, "trace has more than one hard link"
        chunks = []
        while True:
            chunk = os.read(fds[-1], 1 << 20)
            if not chunk:
                return b"".join(chunks), None
            chunks.append(chunk)
    except OSError as e:
        if e.errno == errno.ENOENT:
            return None, "trace file not found"
        return None, "trace not opened (a symlink, a non-directory or unreadable below the root): %s" % e.strerror
    finally:
        for fd in fds:
            os.close(fd)


def read_trace(tp, input_dir, trace_root):
    """Return (trace bytes, None) or (None, reason)."""
    if not isinstance(tp, str) or not tp:
        return None, "no tracePath recorded"
    path = os.path.normpath(tp if os.path.isabs(tp) else os.path.join(input_dir, tp))
    found = locate(path, trace_root)
    if not found:
        warn("warning: tracePath outside the allowed roots, not opened: %r" % tp)
        return None, "tracePath outside the allowed roots (not opened)"
    data, reason = open_confined(*found)
    if data is None:
        warn("note: %s: %r" % (reason, tp))
    return data, reason


def write_tree(model, root, input_dir, trace_root):
    it = os.path.join(root, "iteration-1")
    os.mkdir(it)
    bench_runs, contamination, counts = [], [], {"contaminated": 0, "clean": 0, "unchecked": 0}
    for case in model["cases"]:
        cdir = os.path.join(it, case["name"])
        os.mkdir(cdir)
        write_json(os.path.join(cdir, "eval_metadata.json"),
                   {"eval_id": case["eval_id"], "eval_name": case["name"], "prompt": case["prompt"],
                    "assertions": case["assertions"]})
        for run in case["runs"]:
            conf = run["configuration"]
            rdir = os.path.join(cdir, conf, "run-%d" % run["run_number"])
            os.makedirs(os.path.join(rdir, "outputs"))
            data, reason = read_trace(run["tracePath"], input_dir, trace_root)
            evidence, tool_calls = [], None
            if data is not None:
                with open(os.path.join(rdir, "outputs", "trace.jsonl"), "xb") as f:
                    f.write(data)
                evidence, tool_calls = scan_trace(data.decode("utf-8", errors="replace"), model["anchors"])
                status = "contaminated" if evidence else "clean"
            else:
                status = "unchecked"
            counts[status] += 1
            entry = {"eval_name": case["name"], "configuration": conf, "run_number": run["run_number"],
                     "status": status, "tracePath": run["tracePath"], "evidence": evidence}
            if reason:
                entry["reason"] = reason
            contamination.append(entry)

            shown = [g for g in run["graders"] if conf == "with_skill" or g["name"] not in case["excluded"]]
            exps = [{"text": g["text"], "passed": g["passed"], "evidence": g["evidence"]} for g in shown]
            write_json(os.path.join(rdir, "grading.json"), {"expectations": exps, "summary": summarize(exps)})
            write_json(os.path.join(rdir, "timing.json"), {"total_duration_seconds": run["duration"]})

            comp = [{"text": g["text"], "passed": g["passed"], "evidence": g["evidence"]}
                    for g in run["graders"] if g["name"] not in case["excluded"]]
            s = summarize(comp)
            notes = []
            if run["error"]:
                notes.append("error: %s" % run["error"])
            if status != "clean":
                notes.append("trace scan: %s (see contamination.json)" % status)
            bench_runs.append({"eval_id": case["eval_id"], "eval_name": case["name"], "configuration": conf,
                               "run_number": run["run_number"],
                               "result": {"pass_rate": s["pass_rate"], "passed": s["passed"], "failed": s["failed"],
                                          "total": s["total"], "time_seconds": run["duration"], "tokens": None,
                                          "tool_calls": tool_calls, "errors": 1 if run["error"] else 0},
                               "expectations": comp, "notes": notes})

    configs = [c for c in ("with_skill", "without_skill") if any(r["configuration"] == c for r in bench_runs)]
    by_conf = {c: [r["result"] for r in bench_runs if r["configuration"] == c] for c in configs}
    run_summary = {}
    for c, results in by_conf.items():
        times = [r["time_seconds"] for r in results if r["time_seconds"] is not None]
        run_summary[c] = {"pass_rate": stats([r["pass_rate"] for r in results]),
                          "time_seconds": stats(times) if times else None, "tokens": None}
    if len(configs) < 2:
        run_summary["delta"] = {"pass_rate": None, "time_seconds": None, "tokens": None}
    else:
        a, b = run_summary[configs[0]], run_summary[configs[1]]
        no_time = any(r["time_seconds"] is None for c in configs for r in by_conf[c])
        run_summary["delta"] = {"pass_rate": "%+.2f" % (a["pass_rate"]["mean"] - b["pass_rate"]["mean"]),
                                "time_seconds": None if no_time else "%+.1f" % (a["time_seconds"]["mean"] - b["time_seconds"]["mean"]),
                                "tokens": None}

    notes = []
    for case in model["cases"]:
        if case["excluded"]:
            notes.append("%s: graders excluded from the both-arms comparison (withOnly or scored: false; shown only "
                         "in with_skill grading.json, left out of benchmark results): %s"
                         % (case["name"], ", ".join(case["excluded"])))
    for label, key in (("Time", "time_seconds"), ("Token count", "tokens")):
        if any(r[key] is None for results in by_conf.values() for r in results):
            per = ", ".join("%d of %d %s runs" % (sum(r[key] is not None for r in results), len(results), c)
                            for c, results in by_conf.items())
            nodelta = len(configs) > 1 and run_summary["delta"][key] is None
            notes.append("%s recorded for %s%s" % (label, per, ", so there is no %s delta." % label.lower() if nodelta else "."))
    notes.append("Trace scan: %d contaminated, %d clean, %d unchecked of %d runs (see contamination.json)."
                 % (counts["contaminated"], counts["clean"], counts["unchecked"], len(bench_runs)))

    suite = model["suite"]
    models = sorted({c["model"] for c in model["cases"] if isinstance(c["model"], str)})
    per_conf = {}
    for r in bench_runs:
        k = (r["configuration"], r["eval_id"])
        per_conf[k] = per_conf.get(k, 0) + 1
    write_json(os.path.join(it, "benchmark.json"), {
        "metadata": {
            "skill_name": ", ".join(str(p.get("name")) for p in model["plugins"] if isinstance(p, dict) and p.get("name")) or "<skill-name>",
            "skill_path": model["plugins"][0]["path"] if model["plugins"] else "<path/to/skill>",
            "executor_model": ", ".join(models) or "<model-name>",
            "analyzer_model": suite.get("judgeModel") or "<model-name>",
            "timestamp": model["agg"].get("startedAt"),
            "evals_run": [c["eval_id"] for c in model["cases"]],
            "runs_per_configuration": max(per_conf.values(), default=0),
        },
        "runs": bench_runs, "run_summary": run_summary, "notes": notes,
    })
    write_json(os.path.join(it, "contamination.json"), {
        "anchors": model["anchors"],
        "allowed_trace_roots": {"temp": sorted(temp_roots()), "trace_root": trace_root},
        "runs": contamination,
    })


def main():
    ap = argparse.ArgumentParser(description="Convert a plugin-eval aggregate-result.json to skill-creator's workspace layout.")
    ap.add_argument("input", help="path to aggregate-result.json")
    ap.add_argument("--out", help="output directory (default: <input dir>/skill-creator); must not exist")
    ap.add_argument("--trace-root", help="test-only: also read traces whose real path lies inside this directory")
    args = ap.parse_args()

    input_path = os.path.abspath(args.input)
    input_dir = os.path.dirname(input_path)
    out = os.path.abspath(args.out) if args.out else os.path.join(input_dir, "skill-creator")
    trace_root = os.path.realpath(args.trace_root) if args.trace_root else None

    try:
        with open(input_path, encoding="utf-8") as f:
            agg = json.load(f)
        model = build_model(agg)
    except OSError as e:
        warn("error: cannot read input: %s" % e)
        return 1
    except ValueError as e:
        warn("error: input is not valid JSON: %s" % e)
        return 2
    except InputError as e:
        warn("error: %s" % e)
        return 2

    if os.path.lexists(out):
        warn("error: output already exists, refusing to replace it: %s" % out)
        return 1
    if not os.path.isdir(os.path.dirname(out)):
        warn("error: parent of the output directory does not exist: %s" % os.path.dirname(out))
        return 1
    tmp = "%s.tmp-%d" % (out, os.getpid())
    try:
        os.mkdir(tmp)
    except OSError as e:
        warn("error: cannot create %s: %s" % (tmp, e))
        return 1
    try:
        write_tree(model, tmp, input_dir, trace_root)
        if os.path.lexists(out):
            raise OSError("output appeared while building: %s" % out)
        os.rename(tmp, out)
    except BaseException as e:
        shutil.rmtree(tmp, ignore_errors=True)
        if isinstance(e, Exception):
            warn("error: %s" % e)
            return 1
        raise
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
