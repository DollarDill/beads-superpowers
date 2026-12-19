---
sidebar:
  order: 2
description: Install beads-superpowers via the native plugin system or npx for Claude Code, Codex, and OpenCode. Set up your first project with bd init in under 5 minutes.
---

<!-- Role: install + first-session setup, per harness. Does NOT belong here: how the workflow runs (workflow.md) or what the machinery does with memory (memory.md). -->

# Getting Started

## Prerequisites

**`bd` must be installed before the plugin will work.** The plugin registers hooks that call `bd` on every session start; if `bd` isn't present, those hooks fail silently and you lose persistent memory.

```bash
brew install beads          # macOS / Linux
# or
npm install -g @beads/bd    # any platform
```

Verify with `bd version` — **bd v1.4.0 or newer is required.** It fixes two ways a cloned repo could misuse your machine: a committed `.beads/.env` could copy shell secrets into synced settings, and committed shared config (or a replicated config row) could point your bd credentials (tracker tokens, the AI API key, `BEADS_DOLT_PASSWORD`) at another server (beads CHANGELOG [1.4.0-rc.1] Security). In a repo you don't fully trust, still read the Dolt server host from the repo's `.beads/` files (`metadata.json`, `config.yaml`, `.env`) before running any bd command there: in server mode, any bd command that opens the database sends `BEADS_DOLT_PASSWORD` to that host. Then install the plugin (see below), then run `bd init` in each project.

**Upgrading from bd 1.3.x.** bd 1.4.0 refuses every command on an existing beads database, reads and `bd export` included, until a one-way schema migration (`bd migrate schema`) runs, and going back means restoring a backup. Back up with your current bd *before* installing 1.4.0, then run the migration yourself, once the store is ready. Upgrade bd on every machine that shares the database; for a remote-backed store only one clone migrates (and pushes), and the others pull with their old bd first or re-bootstrap afterwards. After migrating, run `bd recompute-blocked` once per workspace (stale blocked flags can hide ready beads). If you use Gas City (`gc`), upgrade gc to 1.5.2 first: gc 1.5.1 and older cannot use a store bd 1.4.0 migrated. Your agent will not run the migration for you. The project-init skill has the steps, including remote-backed stores. Upstream release notes: <https://github.com/gastownhall/beads/releases/tag/v1.4.0>.

**Note:** Native plugin install (Tier 1) installs skills automatically for all three. Hooks come along too for Claude Code and OpenCode. Codex runs no SessionStart hook by design - its agent loads beads context with `bd prime` (see Codex CLI below). None of the three runs `bd init` for you - do that yourself per project.

**Optional:** A [DoltHub](https://dolthub.com) account if you want cross-session sync via `bd dolt push/pull`. Without it, beads still works locally.

!!! info "Go deeper - upstream Beads docs"
    - [Installation](https://beads.gascity.com/getting-started/installation) - every `bd` install channel (brew, npm, curl, go), platform notes, upgrades

## Supported Platforms

### Tier 1 - Verified

These paths are tested end-to-end. Prefer them.

| CLI | Install method |
|-----|---------------|
| Claude Code | Native plugin marketplace (see below) |
| Codex CLI | Native plugin marketplace (skills; no SessionStart hook by design - see below) |
| OpenCode | git plugin spec in `opencode.json` (see below) |

### Tier 2 - Best-effort

Config validated; not E2E-tested by us. Use with that in mind.

| CLI | Install | Update | Notes |
|-----|---------|--------|-------|
| Cursor | `/add-plugin beads-superpowers` (in Cursor Agent) | Marketplace UI | config validated by us; not E2E-tested |
| Gemini CLI | `gemini extensions install https://github.com/DollarDill/beads-superpowers` | - | config validated by us; not E2E-tested |
| GitHub Copilot CLI | `copilot plugin marketplace add DollarDill/beads-superpowers` then `copilot plugin install beads-superpowers@beads-superpowers-marketplace` | `copilot plugin update beads-superpowers` | rides the Claude-plugin fallback (skills + session-start via the shared `hooks/hooks.json`), the same mechanism upstream ships; requires Copilot CLI v1.0.11+ |
| Kimi Code | `/plugins install https://github.com/DollarDill/beads-superpowers` (run `/new` after) | - | |
| Devin CLI | `devin plugins install DollarDill/beads-superpowers` | - | manifest-only; auto-discovers `skills/`, no session hook so the agent self-primes with `bd prime`; config validated by us, not E2E-tested |
| Hermes Agent | `hermes plugins install DollarDill/beads-superpowers` | - | registers skills natively and injects the bootstrap (including beads context) via `pre_llm_call`; config validated by us, not E2E-tested |
| Antigravity | `agy plugin install https://github.com/DollarDill/beads-superpowers` | - | native manifest `.antigravity-plugin/plugin.json`; no session-start hook, so it bootstraps through skill discovery (the `using-superpowers` description) and beads context is not injected; not E2E-tested by us, and the manifest has not been validated against `agy` (it ships without the Marketplace logo field) |
| Factory Droid | `droid plugin marketplace add https://github.com/DollarDill/beads-superpowers` then `droid plugin install beads-superpowers@beads-superpowers-marketplace` | - | reuses the Claude plugin manifest - the same mechanism upstream verified; not E2E-tested by us |
| Pi | `pi install git:github.com/DollarDill/beads-superpowers` | - | config validated by us; not E2E-tested |

## Install the plugin

> **⚠️ Coexistence warning:** Do not install alongside [obra/superpowers](https://github.com/obra/superpowers). Skill names collide - pick one or the other.

### Claude Code

```bash
claude plugin marketplace add DollarDill/beads-superpowers
claude plugin install beads-superpowers@beads-superpowers-marketplace
```

Or as slash commands inside a Claude Code session: `/plugin marketplace add DollarDill/beads-superpowers` then `/plugin install beads-superpowers@beads-superpowers-marketplace`.

### Codex CLI

```bash
codex plugin marketplace add DollarDill/beads-superpowers
codex plugin install beads-superpowers@beads-superpowers-marketplace
```

Codex runs no SessionStart hook by design, the same as upstream superpowers: it discovers the skills natively, and the agent loads your beads context by running `bd prime` (you can also run it yourself).

### OpenCode

Add to the `plugin` array in your `opencode.json` (global or project-level):

```json
{
  "plugin": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git"]
}
```

Restart OpenCode. Skills auto-register and the session bootstrap + beads context inject automatically - no other steps. Details, version pinning, migration from pre-0.12 installer copies, and troubleshooting: [.opencode/INSTALL.md](https://github.com/DollarDill/beads-superpowers/blob/main/.opencode/INSTALL.md).

### npx (Vercel Skills CLI)

```bash
npx skills add DollarDill/beads-superpowers -a claude-code -g --copy -y
# Use -a codex to also install for Codex CLI.
```

Installs the skills only - no hooks. Skill activation relies on your harness's native skill discovery. For the full experience (session-start injection of skill context + a composed beads context), use the plugin install. To get beads context on an npx install, run `bd setup claude` (beads' own hook installer).

## First project setup

Initialise beads in your project:

```bash
cd your-project
bd init --skip-agents
```

This creates `.beads/` (config, metadata, git hooks). Since bd v1.3.0, `bd init` also writes agent files (`AGENTS.md` and Claude/Codex/Cursor setup) unless you pass `--skip-agents`; the plugin supplies that context, so skip them. If bd's own prime hook is also registered (`bd setup claude`, or bd's Cursor hooks), the plugin's session-start hook keeps its curated beads context and prints a one-line notice naming the remedy.

### Add a dedicated beads remote

Set this up in the same pass as `bd init`, not as an afterthought: add a **dedicated beads remote** - a repo separate from your code - so your task history syncs across sessions and machines.

```bash
bd dolt remote add origin git@github.com:your-org/your-repo-beads.git
bd dolt push    # test the connection
```

A brand-new empty remote needs an initial commit before that first push succeeds - create it with a README, then add the remote and push.

Dolt history retains deleted rows, so a remote that matches your code repo makes that full history public too. A dedicated private repo keeps issue data auth-gated while your code stays public. bd v1.3.0+ ships a collision guard that refuses a URL matching your git origin unless you pass `--allow-git-origin`, but a separate remote is still the recommendation.

Without a remote, beads still works entirely locally.

!!! info "Go deeper - upstream Beads docs"
    - [Core concepts](https://beads.gascity.com/core-concepts) - how the Dolt-backed database and sync model work
    - [Recovery guides](https://beads.gascity.com/recovery) - when a sync fails or history diverges

## Updating

**Claude Code:**

```bash
claude plugin marketplace update beads-superpowers-marketplace
```

**Codex CLI:**

```bash
codex plugin marketplace update beads-superpowers-marketplace
```

**Copilot CLI:**

```bash
copilot plugin update beads-superpowers
```

**npx:**

```bash
npx skills add DollarDill/beads-superpowers -g --copy -y
```

Re-running `npx skills add` overwrites the existing installation. No `bd init` needed - your existing `.beads/` database is untouched.

**OpenCode:**

Restart OpenCode to pick up the latest commit from the git plugin spec. Some OpenCode/Bun versions cache the resolved git dependency - clear OpenCode's package cache or reinstall the plugin if updates don't appear. To pin a specific version, append a `#vX.Y.Z` ref to the plugin spec. Details: [.opencode/INSTALL.md](https://github.com/DollarDill/beads-superpowers/blob/main/.opencode/INSTALL.md).

## Verify it works

Start a fresh session in your CLI of choice, then:

1. **Check skills loaded:** Type `/skills` (Claude Code/Codex) or check the skill list in OpenCode - you should see {{ skill_count }} skills prefixed with `beads-superpowers:`
2. **Check beads works:** Run `bd ready` and `bd stats` in the terminal

If skills aren't showing, the plugin may not be installed for your CLI. If `bd ready` fails, beads isn't initialised in this project (`bd init --skip-agents`).

## Your first session

When that session starts, the SessionStart hook fires automatically: it injects the skills bootstrap alongside a composed beads context - curated core memories plus a pointer into the knowledge store - so the agent starts oriented instead of blank. You don't have to trigger this yourself; it happens before the agent's first reply.

See [Memory & Sessions](memory.md) for what gets curated and how the knowledge store persists across sessions.

## How the hooks work

Claude Code runs one hook script - **SessionStart** - registered via `hooks/hooks.json`. Codex runs no hook by design (its agent runs `bd prime` instead). The hook fires on every session start, clear, and compact: it reads the `using-superpowers` skill, then composes the beads context described above. If bd's own `bd prime` hook is also registered, the hook keeps its curated beads context and shows a one-time notice naming the remedy.

```mermaid
sequenceDiagram
  participant CC as CLI (Claude Code)
  participant SH as SessionStart Hook
  participant Agent as Agent

  CC->>SH: Session begins
  SH->>SH: Read using-superpowers skill
  SH->>SH: Compose beads context (bd pointer + core memories)
  SH-->>Agent: Inject skills context + beads state
  Note over Agent: Agent is now skill-aware
```

OpenCode uses its own JavaScript plugin (`.opencode/plugins/beads-superpowers.js`) instead of `hooks/hooks.json`, with three in-process hooks: a `config` hook auto-registers the skills, an `experimental.chat.messages.transform` hook injects the same bootstrap into the first user message once per session, and an `experimental.session.compacting` hook re-injects beads context after the context window compacts.

For the curation rules behind that context - salience thresholds, byte budget, what gets dropped - see [Memory & Sessions](memory.md).

## Configuration

**Instruction priority** when things conflict:

1. Your project's `CLAUDE.md` (highest)
2. Plugin skills
3. Default system prompt (lowest)

To override a skill's behaviour, add instructions to your project's `CLAUDE.md` - no need to fork the plugin. Two limits apply: the agent keeps security work in scope even when told to skip it, a stress-test's security branch included, and a conditional skip such as "no TDD in React" applies only when its condition holds.

**Beads project config** lives in `.beads/config.yaml`. The defaults work for most projects.

## Moving off the scripted installer

The scripted installer (`curl … | bash`) was removed in 0.17.0. Install through your harness's plugin channel instead (see [Install the plugin](#install-the-plugin)), or with npx for skills only. If you ever used the script, follow the steps below before you install the plugin.

!!! warning "Security notice"
    Hooks registered by the old installer are affected by a [security advisory](https://github.com/DollarDill/beads-superpowers/security/advisories) fixed in 0.17.0, and they will not receive that fix: there is no 0.17.0 script to upgrade to. Remove them as described here and use the plugin channel.

**Who needs this:**

- **You installed with the script.** Remove what it wrote (below), then install the plugin. If you install the plugin without removing them first, the session bootstrap is injected twice.
- **You installed with the script and later updated with npx.** `npx skills add` updates the skills but never the hook the script wrote, so you still have the old hook. Remove it (below), then run `bd setup claude` for beads context, since npx installs skills only.
- **Your script run used the plugin system** (it said so when it finished). The script wrote no hook and no skill copies, so there is nothing to remove; the plugin manages itself.

**What the script wrote** (every released version from 0.12.0 to 0.16.0, plus the OpenCode copies older versions made):

| Where | What |
|---|---|
| `~/.claude/settings.json` | a `SessionStart` hook whose command names `beads-superpowers-session-start.sh`, and on installs from 0.8.2 or earlier a `UserPromptSubmit` hook naming `beads-superpowers-reminder.sh` |
| `~/.claude/hooks/` | `beads-superpowers-session-start.sh`, the folder `beads-superpowers/`, and on old installs `beads-superpowers-reminder.sh` |
| `~/.claude/skills/` (or the folder you set in `BEADS_SUPERPOWERS_SKILLS_DIR`) | one folder per skill, plus `.beads-superpowers-version` |
| `~/.codex/skills/` | the same skill folders, if Codex was installed |
| `~/.config/opencode/` | before 0.12.0 only: `plugins/beads-superpowers-plugin.ts`, `hooks/session-start` and skill folders in `skills/` |
| `~/.claude/agents/yegge.md` | only if you passed `--with-yegge` |

A leftover `codex_hooks = true` line in `~/.codex/config.toml` is harmless: it is an old spelling of a setting that is now on by default. You can leave it.

### Step 1: see which skill folders are ours

Skill names such as `brainstorming` and `writing-plans` also belong to other skill packs, including upstream superpowers. Never delete a skill folder by name alone. This command deletes nothing: it prints each skill folder the script could have written and says whether it is ours, judged by whether its `SKILL.md` uses beads.

<!-- migration-snippet:list-ours -->
```bash
found=0
for root in "${BEADS_SUPERPOWERS_SKILLS_DIR:-$HOME/.claude/skills}" "$HOME/.codex/skills" "$HOME/.config/opencode/skills"; do
  for name in auditing-upstream-drift brainstorming dispatching-parallel-agents document-release \
      executing-plans finishing-a-development-branch getting-up-to-speed memory-curator project-init \
      receiving-code-review requesting-code-review research-driven-development session-handoff setup \
      stress-test subagent-driven-development systematic-debugging test-driven-development \
      tracking-with-beads using-git-worktrees using-superpowers verification-before-completion \
      write-documentation writing-plans writing-skills; do
    d="$root/$name"
    { [ -e "$d" ] || [ -L "$d" ]; } || continue
    found=1
    if [ -f "$d/SKILL.md" ] && grep -Eq 'beads-superpowers|\bbd (create|close|ready|prime|show|remember)' "$d/SKILL.md"; then
      if [ -L "$d" ]; then echo "ours (symlink: remove the link only)  $d"; else echo "ours  $d"; fi
    else
      echo "not ours  $d"
    fi
  done
done
[ "$found" = 1 ] || echo "nothing found: no skill folders from the script"
```
<!-- /migration-snippet:list-ours -->

Delete only the folders marked `ours`. For a line marked `ours (symlink: remove the link only)`, delete the link itself, never the folder it points to. Leave everything marked `not ours` alone. Then delete `.beads-superpowers-version` from the same skills folder, and the files and folders in `~/.claude/hooks/` listed in the table.

### Step 2: remove the script's hooks from settings.json

This command changes only the hook entries the script added. It first saves a copy of the file as `settings.json.bak-<date-time>`, then removes every hook whose command names `beads-superpowers-session-start.sh` (under `SessionStart`) or `beads-superpowers-reminder.sh` (under `UserPromptSubmit`). Your other hooks and settings stay exactly as they were. If the file cannot be read or is not valid JSON, it changes nothing and says so. If there is nothing to remove, it says so and writes nothing.

<!-- migration-snippet:settings-cleanup -->
```bash
python3 -I - "$HOME/.claude/settings.json" <<'PY'
import json, os, sys, time
path = os.path.realpath(sys.argv[1])
try:
    with open(path, encoding="utf-8") as f:
        raw = f.read()
    data = json.loads(raw)
except FileNotFoundError:
    print("nothing to remove: %s does not exist" % path)
    sys.exit(0)
except (OSError, ValueError) as e:
    print("refusing: %s cannot be read or is not valid JSON (%s); nothing changed" % (path, e), file=sys.stderr)
    sys.exit(1)
ours = {"SessionStart": "beads-superpowers-session-start.sh",
        "UserPromptSubmit": "beads-superpowers-reminder.sh"}
hooks = data.get("hooks") if isinstance(data, dict) else None
removed = 0
if isinstance(hooks, dict):
    for event, needle in ours.items():
        groups = hooks.get(event)
        if not isinstance(groups, list):
            continue
        kept_groups = []
        for group in groups:
            inner = group.get("hooks") if isinstance(group, dict) else None
            if not isinstance(inner, list) or not inner:
                kept_groups.append(group)
                continue
            kept = [h for h in inner if not (isinstance(h, dict) and needle in str(h.get("command", "")))]
            removed += len(inner) - len(kept)
            if kept:
                group["hooks"] = kept
                kept_groups.append(group)
        if kept_groups:
            hooks[event] = kept_groups
        elif groups:
            del hooks[event]
if not removed:
    print("nothing to remove: no beads-superpowers hooks in %s" % path)
    sys.exit(0)
mode = os.stat(path).st_mode & 0o777   # the backup and the new file are never more open than the original
def create_new(name):   # O_EXCL: never reuse or follow an existing file or link
    fd = os.open(name, os.O_WRONLY | os.O_CREAT | os.O_EXCL, mode)
    os.fchmod(fd, mode)   # exactly the original's mode, whatever the umask
    return os.fdopen(fd, "w", encoding="utf-8")
backup = "%s.bak-%s" % (path, time.strftime("%Y%m%d-%H%M%S"))
try:
    f = create_new(backup)
except FileExistsError:
    backup = "%s-%d" % (backup, os.getpid())
    f = create_new(backup)
with f:
    f.write(raw)
tmp = "%s.tmp-beads-superpowers-%d" % (path, os.getpid())
try:
    with create_new(tmp) as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.replace(tmp, path)
except BaseException:
    if os.path.lexists(tmp):
        os.unlink(tmp)
    raise
print("removed %d beads-superpowers hook(s) from %s; backup: %s" % (removed, path, backup))
PY
```
<!-- /migration-snippet:settings-cleanup -->

To edit by hand instead: open `~/.claude/settings.json`, delete each hook object whose `command` names `beads-superpowers-session-start.sh` or `beads-superpowers-reminder.sh`, delete any `hooks` list that this leaves empty, and check the file is still valid JSON (for example with `python3 -m json.tool ~/.claude/settings.json`).

### Step 3: install the plugin

Install for your harness as described in [Install the plugin](#install-the-plugin), then start a new session.

## Troubleshooting

**Skills not loading** - Run `/plugins` to check the plugin is installed, then `/skills` to check skills are visible. If missing, reinstall: `claude plugin marketplace update beads-superpowers-marketplace`.

**`bd: command not found`** - Beads isn't installed or isn't on your PATH. Run `brew install beads` or `npm install -g @beads/bd`, then verify with `bd version`.

**No beads context even though `bd` is installed** - The hook never runs a tool from inside the project: it drops every PATH entry under the current directory or the project root, so a `bd` in `node_modules/.bin` or any other in-project directory is skipped. The project root is `CLAUDE_PROJECT_DIR`, else `CURSOR_PROJECT_DIR`, else the highest directory at or above the current one that holds a `.git`. If your home directory is itself a git repository, that last rule makes your home directory the root, so a `bd` in `~/.local/bin` is skipped too, and the agent's context says so. Set `CLAUDE_PROJECT_DIR` (or `CURSOR_PROJECT_DIR`) to your project directory, or install `bd` outside both the project and your home directory.

**No `.beads` directory** - Run `bd init --skip-agents` in your project directory. If bd's own prime hook is also registered, the plugin keeps its curated context and shows a one-line notice naming the remedy (see Double context injection below).

**Double context injection** - When bd's own prime hook is registered in project or global settings (`bd setup claude`, or bd's Cursor hooks), the plugin keeps its curated context and prints a one-line notice naming the remedy; same-event double-firing under multi-scope hook registration is suppressed by a dedup marker. To keep only the plugin's context, run `bd setup claude --remove` (add `--global` if the hook is in `~/.claude`), or under Cursor remove the `bd cursor-hook` entries from `.cursor/hooks.json`.

**A `.beads/PRIME.md` file appeared** - that's the plugin's guarded safety net: it makes a stray `bd prime` call emit a lean pointer instead of the full default workflow text. On bd 1.3.0 and newer, bd still appends memories to a custom PRIME.md, so the output is the pointer plus capped memories plus an elision banner (the plugin sets `prime.max-memories 1` once, leaving any value you already set). It is only written when `.beads/` exists and never overwrites an existing file. `bd config set custom.prime-safety-net false` stops it being recreated but does not remove an already-written cap — run `bd config unset prime.max-memories` for that, and delete the file to restore full `bd prime` output.

**beads: bd refuses this project's database** - bd 1.4.0 refuses every command on a database created by an older bd until it is migrated, and the session-start hook relays the refusal as this notice (on harnesses that don't show hook output, such as OpenCode and Hermes, your agent tells you instead, as it is instructed to). The migration is one-way and your agent will not run it. If you use Gas City (`gc`), upgrade gc to 1.5.2 first and follow its guide; migrate nothing before that. Back up first (with the older bd if you still have it, otherwise copy `.beads/` while nothing writes to it), then run `bd migrate schema` yourself; or keep using the older bd on this project. On a remote-backed store, read the project-init steps first: only one clone migrates. The project-init skill has the steps, and the "Upgrading from bd 1.3.x" note under Prerequisites links the upstream release notes.

**When a plugin channel misbehaves** - Each harness now has one full install channel, so if it gets stuck, reinstall through it: uninstall the plugin, refresh the marketplace where your harness has one (Claude Code: `claude plugin marketplace update beads-superpowers-marketplace`; Codex: `codex plugin marketplace update beads-superpowers-marketplace`), then install again. For Claude Code's stale-cache case, see the next entry. As a fallback on any harness, `npx skills add DollarDill/beads-superpowers -g --copy -y` installs the skills only; run `bd setup claude` for beads context.

**Stale plugin cache** - The cache doesn't update when you edit skill files locally. Either symlink the cache to your checkout:

```bash
rm -rf ~/.claude/plugins/cache/beads-superpowers-marketplace/beads-superpowers/{{ version }}
ln -s ~/workplace/beads-superpowers \
  ~/.claude/plugins/cache/beads-superpowers-marketplace/beads-superpowers/{{ version }}
```

Or reinstall. Note: `claude plugin update` has a known [cache bug](https://github.com/anthropics/claude-code/issues/14061) - the symlink is more reliable.

**Hook not firing** - Check the hook is executable: `chmod +x hooks/session-start`.

**Stale reminder hook after updating from ≤0.8.2** - Earlier versions registered a per-prompt `beads-superpowers-reminder.sh` hook that no longer ships. The settings cleanup in [Moving off the scripted installer](#moving-off-the-scripted-installer) removes its `UserPromptSubmit` entry along with the session hook.

**`bd dolt push` fails** - You need a beads remote configured first: `bd dolt remote add origin <url>`. Use a dedicated beads remote, not your code repo's URL. If you don't need remote sync, the failure is harmless - beads works fine locally.
