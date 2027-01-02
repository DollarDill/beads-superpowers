#!/usr/bin/env bash
# inside.sh <free|paid> [--case <glob>] [--runs <n>]: the half of run.sh that runs in the container.
# The plugin is in ~/source, read-only. The home folder is hidden from the agent under test.
set -euo pipefail
mode=$1; shift
glob='*' asked=''
for ((i = 1; i < $#; i++)); do n=$((i + 1)); case ${!i} in --case) glob=${!n} ;; --runs) asked=${!n} ;; esac; done
[ "$mode" != free ] || asked=1
cp -R ~/source ~/plugin; cd ~/plugin
# run.sh mounts ~/out for a paid run. Before anything is paid: can the result be saved?
mkdir -p ~/out/traces; : >~/out/eval.log

# Add git and the task list to each session. Print the sessions that must run, and how many times each.
python3 -I - "$glob" "$asked" >/work/expected <<'P'
import fnmatch, pathlib, re, sys
after = pathlib.Path("tests/sessions/after-scaffold.sh").read_text(encoding="utf-8")
names = []
for prompt in sorted(pathlib.Path("evals").rglob("prompt.md")):
    case = prompt.parent
    head = prompt.read_text(encoding="utf-8").split("\n---", 1)[0]
    tags = re.search(r"^tags:(.*)$", head, re.M)
    if not tags:
        continue
    if not re.fullmatch(r"\s*\[.*\]\s*", tags[1]):
        sys.exit(f"sessions: {prompt}: write the tags on one line, as [a, b]")
    if "session" not in re.split(r"[\s\[\],\"']+", tags[1]) or not fnmatch.fnmatchcase(case.name, sys.argv[1]):
        continue
    if "\n  scaffold_script: scaffold.sh\n" not in (case / "case.yaml").read_text(encoding="utf-8"):
        sys.exit(f"sessions: {case}/case.yaml does not run scaffold.sh")
    with open(case / "scaffold.sh", "a", encoding="utf-8") as f:
        f.write("\n" + after)
    names.append(case.name); print(case.name, sys.argv[2])
if not names:
    sys.exit(f"sessions: no case tagged session has a name like {sys.argv[1]}")
if len(names) != len(set(names)):
    sys.exit("sessions: two cases have one name")
P

set -- --model opus --judge-model sonnet "$@"
if [ "$mode" = free ]; then
  # A made-up sign-in, in the form of a real one. The test looks for it from inside the sandbox.
  fake=sk-fake-$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')
  printf '{"claudeAiOauth":{"accessToken":"%s","refreshToken":"%s","expiresAt":4102444800000,"scopes":["user:inference","user:profile"],"subscriptionType":"max"}}' "$fake" "$fake" >~/.claude/.credentials.json
  chmod 600 ~/.claude/.credentials.json
  script=tests/sessions/script.json; [ -f "$script" ] || echo '[]' >"$script"
  # The same look from outside the sandbox must find it. If not, "none" from inside says nothing.
  echo "outside the sandbox, $(probe=$fake bash tests/sessions/free/1-look.sh 2>/dev/null | grep '^sign-in: ')"
  node tests/sessions/fake-model.mjs "$script" & sleep 1
  export ANTHROPIC_BASE_URL=http://127.0.0.1:8098 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
  set -- "$@" --runs 1
fi
# It exits 1 when a grader fails, so its exit code does not say if the sessions ran. The result does.
code=0
claude plugin eval . --tag session --scaffold --allow-tools Bash Write Edit --trust-plugin --ablation none \
  --no-publish --keep-temp -j 3 --json ~/out/result.json "$@" >~/out/eval.log 2>&1 || code=$?
# The kept folders are sealed at the end of a run.
find /work -maxdepth 1 -name 'claude-eval-*' -exec chmod -R u+rwX {} +
python3 -I - "$mode" "$code" <<'P' || { echo "--- the end of eval.log"; tail -20 ~/out/eval.log; exit 1; }
import json, os, pathlib, shutil, sys
mode, code, bad = sys.argv[1], sys.argv[2], 0
out = pathlib.Path.home() / "out"
result = out / "result.json"
if not result.is_file():
    sys.exit(f"sessions: no result file (claude plugin eval exited {code})")
data = json.loads(result.read_text(encoding="utf-8"))
if data.get("partial"):
    bad = 1; print("sessions: the result is partial:", data.get("partialReason"))
expected = dict(line.split() for line in open("/work/expected", encoding="utf-8"))
files = {p.parent.name: {g.stem for g in (p.parent / "graders").glob("*.md")} for p in pathlib.Path("evals").rglob("prompt.md")}
ran = {}
for case in data["cases"]:
    runs = case["arms"]["with"]
    if runs:
        ran[case["name"]] = len(runs)
    for n, run in enumerate(runs, 1):
        why = run.get("error") or run.get("aborted")
        trace = run.get("tracePath") or ""
        # A session could leave a link here to the sign-in, and the copy would hold it.
        linked = trace and os.path.realpath(trace) != trace
        if linked:
            why = "its trace is a symlink"
        elif not why and not os.path.isfile(trace):
            why = "it left no trace"
        bad |= bool(why)
        # A check with a fault in its file is left out, and the session then passes without it.
        graded = {check["name"] for check in run.get("graders") or []}
        for lost in [] if why else sorted(files[case["name"]] - graded):
            bad = 1; print(f"{case['name']} {n}: the check {lost} did not load")
        print(f"{case['name']} {n}: {'ERROR: ' + str(why) if why else 'ran'}" + (f", score {run.get('score')}" if mode == "paid" else ""))
        if linked or not os.path.isfile(trace):
            continue
        saved = out / "traces" / f"{case['name']}-{n}.jsonl"
        shutil.copyfile(trace, saved)
        if mode == "paid":
            continue
        for check in run.get("graders") or []:
            print(f"check {check['name']}: {'pass' if check['passed'] else 'fail'}")
        # What the fake agent's commands printed. The free test reads it.
        for line in open(saved, encoding="utf-8"):
            message = json.loads(line).get("message") if line.startswith("{") else None
            content = message.get("content") if isinstance(message, dict) else None
            for block in content if isinstance(content, list) else []:
                if block.get("type") == "tool_result":
                    print(block["content"] if isinstance(block["content"], str) else json.dumps(block["content"]))
for name, asked in sorted(expected.items()):
    if name not in ran:
        bad = 1; print(f"sessions: {name} did not load")
    elif ran[name] != int(asked):
        bad = 1; print(f"sessions: {name}: {ran[name]} of {asked} runs")
for name in sorted(ran.keys() - expected.keys()):
    bad = 1; print(f"sessions: {name} ran, and nobody asked for it")
sys.exit(bad)
P
