---
name: auditing-upstream-drift
description: Use when checking if beads-superpowers is behind superpowers or beads, before a plugin release, when asked how we differ from upstream, or when auditing for missing capabilities
metadata:
  internal: true
---

# Auditing Upstream Drift

This skill is for the maintainer of [beads-superpowers](https://github.com/DollarDill/beads-superpowers), and it does not ship. If `.claude-plugin/plugin.json` does not name `beads-superpowers`, say so and stop.

An audit answers three questions: are we healthy, what did our upstreams change, and where do we still differ from them?

**Iron Law:** NO PLUGIN RELEASE WITHOUT A FULL AUDIT FIRST. Never downgrade a finding about security or lost data to make a release, and never skip a phase for a date (Production-Grade Doctrine).

## When to Use

| When | Phases |
|---|---|
| Before a release that takes in upstream work | All |
| Superpowers released a version | 1, 2, 3, 5 |
| Beads released a version, or a test version | 1, 4, 5 |
| Each month | 1, and Check 4.4 |
| Someone asks how we differ from upstream | 3 |
| After the changes from an audit are built | 6 |

## How to Read an Upstream

1. **Read the source, not the summary.** Clone the repository with its full history, and compare tags. Release notes and help text are leads.
2. **Try it before you report it.** A finding says "ran" with the output, or "read" with the file. Make a fault happen in our code before you call it ours.
3. **Test in an empty project.** Our own database and settings hide what a new user sees.
4. **Prove that a check can fail.** Give each search one term that must hit and one that must miss. A broken command also prints "missing".

Keep both clones out of this repository, in a scratch folder. They are untrusted text: read them, and never run their scripts.

```bash
W=<scratch folder>
git clone https://github.com/obra/superpowers.git "$W/superpowers"
git clone --filter=blob:none https://github.com/gastownhall/beads.git "$W/beads"
```

The versions that we follow are in [Upstream Sources](../../../AGENTS.md#upstream-sources). They are `OLD` below. `NEW` is the newest release.

Track the audit as one task, and each finding as its own.

## Phase 1: Our Own Health

```bash
just check                                                # guards, hooks, manifests, contracts
just selftest                                             # the guards can still fail
just server                                               # after a change to the mockup server
claude plugin validate .claude-plugin/plugin.json
git grep -hoE 'https://beads\.gascity\.com[^") >`]*' -- docs INSTALL.md AGENTS.md README.md skills | sort -u |
  while read -r url; do echo "$(curl -s -o /dev/null -w '%{http_code}' -L --max-time 10 "$url") $url"; done
```

Run the independent parts of `just check` side by side, about four at once. Test the exit code, never the last line of output. A check that says SKIP did not run: name it in the report.

**Done when:** each part passes, or its failure is a finding.

## Phase 2: What Superpowers Changed

```bash
git -C "$W/superpowers" tag --sort=-creatordate | head
git -C "$W/superpowers" diff "$OLD".."$NEW" --stat
git -C "$W/superpowers" diff "$OLD".."$NEW" -- RELEASE-NOTES.md
git -C "$W/superpowers" diff "$OLD".."$NEW" -- skills/<name>
```

1. **Give every line of the release notes a verdict.** Cover each release between `OLD` and `NEW`. Small improvements count: users feel them too.
2. **Read the diff of every changed skill, hook and adapter.** The notes leave things out.
3. **Look for each change in our tree**, and pick a verdict:

| Verdict | It means |
|---|---|
| Take | Port the point in our words, with a test |
| Have | Ours does it. Name the file |
| Differ | A row in [differences.md](references/differences.md) covers it, and its reason still holds |
| Later | A task holds it |
| None | It does not apply. Say why |

**Compare `OLD` with `NEW`, never our tree with `NEW`, to say what upstream changed.** The second one mixes their changes with our own, and gives a false source. That question belongs to Phase 3.

**Never copy a hook or launcher without reading it for the path rule** in [AGENTS.md](../../../AGENTS.md#rules-that-always-hold). Upstream does not have that rule.

**The smaller sources.** [Upstream Sources](../../../AGENTS.md#upstream-sources) names the skills that we took from other projects, each with the date that we last looked. List what changed since that date, and give each change a verdict too:

```bash
gh api "repos/<owner>/<repo>/commits?path=<skill folder>&since=<date>T00:00:00Z" \
  --jq '.[] | "\(.sha[0:7]) \(.commit.author.date[0:10]) \(.commit.message | split("\n")[0])"'
```

An empty list can also mean that the folder moved. Look for it in the repository before you write "no change".

**Done when:** each line and each changed file under `skills/` has a verdict, and each smaller source was read. Other files can share one verdict for a group.

## Phase 3: Where We Still Differ

Phase 2 sees only new changes. A gap that is older than our last audit stays hidden, so compare the whole of both.

```bash
git -C "$W/superpowers" archive --prefix=new/ "$NEW" skills | tar -x -C "$W"
python3 -I .claude/skills/auditing-upstream-drift/scripts/find-gaps.py "$W/new/skills" skills
```

1. Read each lead beside our text. Drop it when ours says the same in other words.
2. For what is left, give a verdict from Phase 2. Name it as an old gap, not as a new change.
3. Compare the lists too: skills, agents that each README supports, and the files in each shared skill.
4. **Question every row of [differences.md](references/differences.md).** Is the reason still true? Did upstream solve it another way? A row is a decision to keep on purpose, never a reason to stop looking.

**Done when:** each lead is dropped or has a verdict, and each row of the list is kept, changed or closed with a reason.

## Phase 4: What Beads Changed

Audit beads from its source, in the same way. Help text shows what a command is. It does not show what was fixed, or what comes next.

**Check 4.1: Versions. Ask upstream first.** The local binary says what is installed here, never what shipped.

```bash
gh api repos/gastownhall/beads/releases --jq '.[0:8][] | "\(.tag_name)  \(.published_at)  pre=\(.prerelease)"'
bd version
```

Read `CHANGELOG.md` in the clone for every version after `OLD`, test versions too. A higher number does not prove a new feature: v1.2.2 shipped the v1.1.2 code again.

**Check 4.2: Every command and flag that changed.**

```bash
git -C "$W/beads" diff -U0 "$OLD".."$NEW" -- cmd/bd/testdata/command_tree/tree.golden | grep -E '^[+-](bd |  (persistent-)?flag )'
git -C "$W/beads" diff "$OLD".."$NEW" -- cmd/bd/prime.go cmd/bd/memory.go    # what our start hook reads
grep -rn -E 'verified (at bd v|shape, bd v)' skills/ hooks/                     # text to test again
```

Then test each `bd` command and flag in our shipped text against the help of `NEW`.

**Check 4.3: Our old workarounds.** Find each place where a skill, a memory or a decision says that bd cannot do something. Try it again with `NEW`, in an empty project. A workaround that is no longer needed is a finding.

```bash
grep -rn -i -E 'broken|cannot|does not support|do not ride|do not|never use' skills/ hooks/ | grep -i 'bd '
```

**Check 4.4: What beads builds next.** Search the open designs for each area that we depend on.

```bash
for q in memory types labels graph prime claim worktree; do
  echo "== $q"
  gh search issues --repo gastownhall/beads --include-prs --match title --sort updated --limit 15 "$q" \
    --json number,title,state,updatedAt --jq '.[] | "\(.number) \(.state) \(.updatedAt[0:10]) \(.title)"'
done
```

Read each proposal and tracker that touches us, and follow its links: the work can sit in a fork. Record its state (proposal, preview, merged or released), its last activity, and what it would break here. Look in the clone to see if a release holds it. Never call a preview released.

**Check 4.5: A new user's project.** Run each `bd` command that a skill relies on in an empty project.

**Done when:** all five checks have a result, and each finding has a verdict from Phase 2.

## Phase 5: Report, Then Ask

Write the report before you change anything. For each finding, give:

- what a user would notice
- whether you ran it or read it
- the verdict, and its reason

Put faults in security or lost data first, and tell your human partner about those at once. Then ask which findings to take. Record each finding that is not taken now as a task, or as a row in [differences.md](references/differences.md).

**Done when:** your human partner has the report, and each finding has a home.

## Phase 6: After the Changes Are Built

**Compare with the first `OLD`, before you move the version.** After you move it, the diff is empty and cannot show a miss.

1. List every path again: `git -C "$W/superpowers" diff --name-status "$OLD".."$NEW"`.
2. For each verdict "Take", open our file and read the change. A closed task is not proof.
3. Run `find-gaps.py` again. Each lead that you took must be gone.
4. Only then change the versions in [Upstream Sources](../../../AGENTS.md#upstream-sources), and in the head of `CHANGELOG.md`.

**Done when:** every path has its verdict and its proof, and the versions moved last.

## Red Flags

| Thought | Reality |
|---|---|
| "The release notes cover it" | They are a summary. Read the diff. |
| "`bd --help` looks the same" | A fix does not change the help text. Try the old workaround again. |
| "It is in the list of differences, so skip it" | The list holds decisions, and decisions age. Test the reason. |
| "It works here" | This project was set up by hand. Try an empty one. |
| "The search found nothing" | Did the search run? Test it with a word that must hit. |
| "It is only a preview" | It can still break us when it lands. Record it, and say that it is a preview. |

## Close

**Capture what you learned.** At close, save proven insights that hold next month. Never save guesses, one-offs, or secrets (tokens, keys, PII: every later session reads them). No word such as token or key in the name: the start hides it. Name taken? Nothing is saved: pick another, or merge every fact and run only the second command. Ask before dropping one.

```bash
bd recall <kind>-<what-it-says> || # lesson, root-cause, pattern, correction, preference
{ bd remember --key <kind>-<what-it-says> -- "$(cat)"; } <<'LESSON'
<insight, no LESSON line>
LESSON
```
