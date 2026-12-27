#!/usr/bin/env bash
# The plan file and the command that ledger-setup.md teaches, run against real bd:
# a good plan makes the epic, its tasks and their order, and a bad one saves nothing.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DOC="$ROOT/skills/executing-plans/references/ledger-setup.md"
for t in bd python3 git; do command -v "$t" >/dev/null 2>&1 || { echo "SKIP: $t not installed"; exit 0; }; done
fail=0
ok() { echo "   ok:   $1"; }
bad() { echo "   FAIL: $1"; fail=1; }
TMP=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$TMP"' EXIT
unset BEADS_DIR
export BD_NO_REMOTE_ADOPT=1

# The first json block and the first bash block, as the reader gets them
python3 -I - "$DOC" "$TMP" <<'PY' || { echo "   FAIL: ledger-setup.md has no json block and bash block"; exit 1; }
import json, re, sys
doc = open(sys.argv[1], encoding="utf-8").read()
j, b = (re.search(r"^```%s\n(.*?)^```" % k, doc, re.S | re.M) for k in ("json", "bash"))
if not (j and b):
    sys.exit(1)
plan = json.loads(j.group(1))
out = sys.argv[2]
def save(name, p):
    json.dump(p, open(f"{out}/{name}.json", "w"))
def variant(f):
    p = json.loads(json.dumps(plan)); f(p); return p
save("good", plan)
save("bad-link", variant(lambda p: p["edges"][0].update(to_key="nope")))
save("loop", variant(lambda p: p["edges"].append({"from_key": p["edges"][0]["to_key"], "to_key": p["edges"][0]["from_key"]})))
save("unknown-field", variant(lambda p: p["nodes"][1].update(acceptance="x")))
save("bad-parent", variant(lambda p: p["nodes"][1].update(parent_key="nope")))
open(f"{out}/create.sh", "w").write(b.group(1).replace("<plan workspace>/ledger.json", "$1"))
PY

mkdir "$TMP/p" && cd "$TMP/p" || exit 1
git init -q . && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m i
bd init --non-interactive --skip-agents --prefix pg >/dev/null 2>&1 || { bad "bd init"; exit 1; }
count() { bd list --status all --json -n 0 2>/dev/null | python3 -I -c 'import json,sys; print(len(json.load(sys.stdin) or []))'; }

for v in bad-link loop unknown-field bad-parent; do
  out=$(bash "$TMP/create.sh" "$TMP/$v.json" 2>&1); rc=$?
  n=$(count)
  if [ "$rc" -ne 0 ] && [ "$n" = 0 ]; then ok "$v: stopped, and nothing saved"
  else bad "$v: exit $rc, $n saved: $out"; fi
done

out=$(bash "$TMP/create.sh" "$TMP/good.json" 2>/dev/null) || bad "the good plan was refused: $out"
epic=$(printf '%s' "$out" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["ids"]["epic"])' 2>/dev/null)
want=$(python3 -I -c 'import json,sys; print(len(json.load(open(sys.argv[1]))["nodes"]))' "$TMP/good.json")
if [ -n "$epic" ] && [ "$(count)" = "$want" ]; then ok "the good plan: $want items from one command"; else bad "the good plan: epic '$epic', $(count) of $want"; exit 1; fi
ready=$(bd ready --parent "$epic" --json 2>/dev/null | python3 -I -c 'import json,sys; print("|".join(x["title"].split(":")[0] for x in json.load(sys.stdin)))')
if [ "$ready" = "Task 1" ]; then ok "only the first task is ready"; else bad "ready: $ready"; fi
found=$(bd list -t epic --status open --desc-contains 'Plan: ' --json 2>/dev/null)
if grep -qF "\"$epic\"" <<<"$found"; then ok "a later session finds the epic by its plan"; else bad "the Plan: line does not find the epic"; fi
lint=0
for i in $(bd list --status all --json -n 0 | python3 -I -c 'import json,sys; [print(x["id"]) for x in json.load(sys.stdin)]'); do
  said=$(bd lint "$i" 2>&1); grep -q 'No template warnings' <<<"$said" || lint=1
done
if [ "$lint" = 0 ]; then ok "bd lint has no complaint"; else bad "bd lint complains"; fi

if [ "$fail" = 0 ]; then echo "test-plan-graph: PASS"; else echo "test-plan-graph: FAIL"; fi
exit "$fail"
