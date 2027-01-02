#!/usr/bin/env bash
# The command that ledger-setup.md teaches, and the help of bd that it names, run against real bd:
# a good plan makes the epic, its tasks and their order, and a bad one saves nothing.
# Then the file that adds tasks to work that exists: its links hold, and a wrong ID saves nothing.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DOC="$ROOT/skills/executing-plans/references/ledger-setup.md"
fail=0
ok() { echo "   ok:   $1"; }
bad() { echo "   FAIL: $1"; fail=1; }

# Every place that makes several tasks uses the one command. This part needs no bd.
cd "$ROOT" || exit 1
old_ways=$({ grep -rnF 'bd batch' skills example-workflow hooks/session-start
  grep -rnF 'bd import' skills example-workflow hooks/session-start | grep -v '^skills/project-init/'
  grep -rnF 'bd dep add' skills example-workflow hooks/session-start | grep -v '^skills/brainstorming/references/after-the-design.md:'
} | cut -c1-160)
if [ -z "$old_ways" ]; then ok "every site: no older way to make several tasks"; else bad "every site: an older way is left:"; printf '%s\n' "$old_ways"; fi
lost=""
for f in skills/{using-superpowers,executing-plans,subagent-driven-development,writing-plans,finishing-a-development-branch,research-driven-development,document-release,memory-curator,diagnosing-superpowers}/SKILL.md \
  skills/subagent-driven-development/references/breaker-trip.md hooks/session-start; do
  grep -qiE 'bd create --graph|ledger setup|ledger-setup\.md' "$f" || lost="$lost $f"
done
if [ -z "$lost" ]; then ok "every site: names the one command"; else bad "every site: does not name the one command:$lost"; fi

for t in bd python3 git; do command -v "$t" >/dev/null 2>&1 || { echo "SKIP: $t not installed, so only the sites were checked"; exit "$fail"; }; done
TMP=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$TMP"' EXIT
for v in $(env | sed -nE 's/^((BEADS|BD)_[A-Za-z0-9_]*)=.*/\1/p'); do unset "$v"; done
export BD_NO_REMOTE_ADOPT=1

# The page copies no format: it names the help of bd. So that help must go on holding all that an agent needs.
if grep -q '^```json' "$DOC"; then bad "the page copies the format of bd's file"; else ok "the page copies no format of bd"; fi
if grep -qF 'bd help --doc create' "$DOC"; then ok "the page names the help that has the format"; else bad "the page does not name the help that has the format"; fi
# shellcheck disable=SC2016  # the backticks are in the page
if grep -qF '`from_key` waits for `to_key`' "$DOC"; then ok "the page says which way a link points"; else bad "the page does not say which way a link points"; fi
help=$(bd help --doc create 2>/dev/null)
for field in '"nodes"' '"edges"' '"key"' '"from_key"' '"to_key"' '"parent_key"' parent_id to_id '"notes"' '"labels"' '"metadata"' '"defer_until"'; do
  grep -qF -- "$field" <<<"$help" || bad "bd help --doc create does not explain $field"
done

# bd takes from_id too, and its help leaves it out. So the page says it. The join tests below prove that it works.
if grep -qF 'from_id' "$DOC"; then ok "the page names from_id"; else bad "the page does not name from_id"; fi

# The plan that an agent makes from the page and that help, and the first bash block of the page
python3 -I - "$DOC" "$TMP" <<'PY' || { echo "   FAIL: ledger-setup.md has no bash block"; exit 1; }
import json, re, sys
doc = open(sys.argv[1], encoding="utf-8").read()
b = re.search(r"^```bash\n(.*?)^```", doc, re.S | re.M)
if not b:
    sys.exit(1)
plan = json.loads(r"""
{
  "nodes": [
    {"key": "epic", "type": "epic", "priority": 2, "title": "Epic: <plan-name>",
     "description": "<goal>\nPlan: <plan file path>\nSpec: <spec file path or 'none reachable'>\n\n## Success Criteria\n- <measurable outcome from the plan's Goal>"},
    {"key": "t1", "type": "task", "priority": 2, "parent_key": "epic", "title": "Task 1: <title>",
     "description": "<summary>\n\n## Acceptance Criteria\n- <outcome>"},
    {"key": "t2", "type": "task", "priority": 2, "parent_key": "epic", "title": "Task 2: <title>",
     "description": "<summary>\n\n## Acceptance Criteria\n- <outcome>"}
  ],
  "edges": [
    {"from_key": "t2", "to_key": "t1"}
  ]
}
""")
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
open(f"{out}/join.tmpl", "w").write(r"""
{
  "nodes": [
    {"key": "n1", "type": "task", "priority": 2, "parent_id": "<epic-id>", "title": "<title>",
     "notes": "Severity: Important\nConfidence: Confirmed\nEvidence: <file:line>"},
    {"key": "n2", "type": "task", "priority": 2, "parent_id": "<epic-id>", "title": "[spec] <title>",
     "notes": "Severity: Minor\nConfidence: Speculative\nEvidence: none"}
  ],
  "edges": [
    {"from_id": "<blocked-id>", "to_key": "n1"},
    {"from_key": "n2", "to_id": "<task-id>"}
  ]
}
""")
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

# Tasks that join work that exists
old_epic=$(bd create "Old epic" -t epic --silent)
old_task=$(bd create "Old task" -t task --parent "$old_epic" --silent)
old_blocked=$(bd create "Old blocked" -t task --parent "$old_epic" --silent)
ready_now() { bd ready --parent "$old_epic" --json -n 0 2>/dev/null | python3 -I -c 'import json,sys; print("|".join(sorted(x["id"] for x in json.load(sys.stdin) or [])))'; }
  python3 -I - "$TMP" "$old_epic" "$old_task" "$old_blocked" <<'PY' || bad "join: the files were not written"
import json, sys
out, epic, task, blocked = sys.argv[1:]
text = open(f"{out}/join.tmpl", encoding="utf-8").read()
for name, real in (("<epic-id>", epic), ("<task-id>", task), ("<blocked-id>", blocked)):
    assert name in text, name
    text = text.replace(name, real)
plan = json.loads(text)
def save(name, f=lambda p: None):
    p = json.loads(json.dumps(plan)); f(p)
    json.dump(p, open(f"{out}/{name}.json", "w"))
def edge(p, field): return next(e for e in p["edges"] if field in e)
save("join")
save("wrong-parent", lambda p: p["nodes"][-1].update(parent_id="pg-nope"))
save("wrong-to", lambda p: edge(p, "to_id").update(to_id="pg-nope"))
save("wrong-from", lambda p: edge(p, "from_id").update(from_id="pg-nope"))
save("loop-through-old", lambda p: p["edges"].append({"from_key": edge(p, "from_id")["to_key"], "to_id": blocked}))
hostile = "It's `touch PWNED1` $(touch PWNED2) \"q\" \\ $HOME"
save("hostile", lambda p: (p.update(edges=[]), p["nodes"][0].update(title=hostile, notes=hostile + "\nline two"), p["nodes"].pop()))
json.dump({"nodes": [{"key": "k", "type": "decision", "title": "A note", "description": "Why", "labels": ["kb", "topic"],
    "defer_until": "2099-01-01T00:00:00Z", "metadata": {"doc": "docs/a.md"}}]}, open(f"{out}/note.json", "w"))
PY
  before=$(count)
  for v in wrong-parent wrong-to wrong-from loop-through-old; do
    out=$(bash "$TMP/create.sh" "$TMP/$v.json" 2>&1); rc=$?
    if [ "$rc" -ne 0 ] && [ "$(count)" = "$before" ]; then ok "$v: stopped, and nothing saved"; else bad "$v: exit $rc, $before before and $(count) after: $out"; fi
  done
  out=$(bash "$TMP/create.sh" "$TMP/join.json" 2>/dev/null) || bad "join: refused: $out"
  first=$(printf '%s' "$out" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["ids"]["n1"])' 2>/dev/null)
  if [ -n "$first" ] && [ "$(count)" = $((before + 2)) ]; then ok "join: two new items"; else bad "join: first '$first', $before before and $(count) after"; fi
  said=$(bd list --parent "$old_epic" --json -n 0 | python3 -I -c '
import json, sys
new = [x for x in json.load(sys.stdin) if not x["title"].startswith("Old ")]
print(len(new), all(all(k in (x.get("notes") or "") for k in ("Severity: ", "\nConfidence: ", "\nEvidence: ")) for x in new))')
  if [ "$said" = "2 True" ]; then ok "join: both are under the old epic, with their stamps"; else bad "join: children and stamps: $said"; fi
  want=$(printf '%s\n' "$first" "$old_task" | LC_ALL=C sort | paste -sd'|' -)
  if [ "$(ready_now)" = "$want" ]; then ok "order: a new task holds up an old one, and waits for another"; else bad "order: ready $(ready_now), want $want"; fi

  out=$(bash "$TMP/create.sh" "$TMP/hostile.json" 2>&1) || bad "hostile text: refused: $out"
  if bd list --parent "$old_epic" --json -n 0 | python3 -I -c '
import json, sys
want = json.load(open(sys.argv[1]))["nodes"][0]
sys.exit(not any(x["title"] == want["title"] and x.get("notes") == want["notes"] for x in json.load(sys.stdin)))' "$TMP/hostile.json" \
    && [ -z "$(find "$TMP" -name 'PWNED*')" ]; then ok "hostile text: saved whole, and nothing ran"; else bad "hostile text: changed, or it ran"; fi

  out=$(bash "$TMP/create.sh" "$TMP/note.json" 2>/dev/null) || bad "note: refused: $out"
  said=$(bd list --label kb --status all --json -n 0 | python3 -I -c '
import json, sys
for x in json.load(sys.stdin): print(x["status"], x["defer_until"][:10], x["metadata"]["doc"], ",".join(sorted(x["labels"])))')
  if [ "$said" = "deferred 2099-01-01 docs/a.md kb,topic" ]; then ok "a knowledge note: deferred, with its labels and its document"; else bad "note: $said"; fi

# One missing task that holds up another: the short command, with its link
bd create "Missing: x" -t task --parent "$old_epic" --deps "blocks:$old_task" --silent >/dev/null || bad "one link: refused"
if grep -qF "$old_task" < <(ready_now | tr '|' '\n'); then bad "one link: the old task is still ready"; else ok "one link: the old task waits for the new one"; fi

if [ "$fail" = 0 ]; then echo "test-plan-graph: PASS"; else echo "test-plan-graph: FAIL"; fi
exit "$fail"
