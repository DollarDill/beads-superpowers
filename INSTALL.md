# Install beads-superpowers

You need a coding agent, a git project, and [bd](https://github.com/gastownhall/beads) 1.4.0 or newer.

![Install bd, add the plugin for your agent, set up each project, then run getting-up-to-speed](docs/assets/install.svg)

> [!WARNING]
> Remove [obra/superpowers](https://github.com/obra/superpowers) first if you have it. The two plugins use the same skill names.

## 1. Install bd

```bash
brew install beads                                      # macOS and Linux
npm install -g --allow-scripts=@beads/bd @beads/bd      # any platform
bd version                                              # 1.4.0 or newer
```

If you have an older bd with a database in use, [upgrade it safely](docs/guides/upgrade.md) instead.

## 2. Add the plugin

Find your agent, and run its commands. We test Claude Code, Codex and OpenCode in full. [What we checked on the others](README.md#supported-agents).

### Claude Code

```bash
claude plugin marketplace add DollarDill/beads-superpowers
claude plugin install beads-superpowers@beads-superpowers-marketplace
```

### Codex

```bash
codex plugin marketplace add DollarDill/beads-superpowers
codex plugin install beads-superpowers@beads-superpowers-marketplace
```

### OpenCode

Add this to `opencode.json`, then restart OpenCode. On version 1:

```json
{
  "plugin": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git"]
}
```

On version 2.0.4 or newer, the name has an "s":

```json
{
  "plugins": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git"]
}
```

### Antigravity

```bash
agy plugin install https://github.com/DollarDill/beads-superpowers
```

### Cursor

In Cursor Agent:

```text
/add-plugin beads-superpowers
```

### Devin CLI

```bash
devin plugins install DollarDill/beads-superpowers
```

### Factory Droid

```bash
droid plugin marketplace add https://github.com/DollarDill/beads-superpowers
droid plugin install beads-superpowers@beads-superpowers-marketplace
```

### Gemini CLI

```bash
gemini extensions install https://github.com/DollarDill/beads-superpowers
```

### GitHub Copilot CLI

You need version 1.0.11 or newer.

```bash
copilot plugin marketplace add DollarDill/beads-superpowers
copilot plugin install beads-superpowers@beads-superpowers-marketplace
```

### Grok Build

```bash
grok plugin install DollarDill/beads-superpowers --trust
```

Grok does not show its model what a start hook prints. So the agent loads your memories itself.

### Hermes Agent

```bash
hermes plugins install DollarDill/beads-superpowers
```

### Kimi Code

```text
/plugins install https://github.com/DollarDill/beads-superpowers
/new
```

### Muse

```bash
git clone https://github.com/DollarDill/beads-superpowers.git
muse plugins install ./beads-superpowers
muse plugins approve beads-superpowers
```

Keep the folder, as updates come from it. The last command lets the start hooks run. Muse uses plugins only in a project that you trust.

### Pi

```bash
pi install git:github.com/DollarDill/beads-superpowers
```

### Qwen Code

```bash
qwen extensions install DollarDill/beads-superpowers:beads-superpowers
```

### Any other agent

This adds the skills only:

```bash
npx skills add DollarDill/beads-superpowers -g --copy -y
```

If an install fails, [tell us](https://github.com/DollarDill/beads-superpowers/issues).

## 3. Set up each project

```bash
cd your-project
bd init --skip-agents
```

The flag stops bd from writing its own agent files. The plugin gives your agent that context.

Your tasks stay on this machine. To use them on another one, [share the database](docs/guides/share-one-database.md).

## 4. Check that it works

Start a new session and run the `getting-up-to-speed` skill. On Claude Code:

```text
/beads-superpowers:getting-up-to-speed
```

On another agent, ask it to use the `getting-up-to-speed` skill. You get a report of where the project stands.

Run it at the start of every session.

## Update

Claude Code:

```bash
claude plugin marketplace update beads-superpowers-marketplace
claude plugin update beads-superpowers@beads-superpowers-marketplace
```

Codex:

```bash
codex plugin marketplace update beads-superpowers-marketplace
```

GitHub Copilot CLI:

```bash
copilot plugin update beads-superpowers
```

Grok Build:

```bash
grok plugin update beads-superpowers
```

Muse:

```bash
git -C beads-superpowers pull
muse plugins update beads-superpowers
muse plugins approve beads-superpowers
```

Muse turns a start hook off when an update changes it. The last command turns it on again. Without it, a session starts with no first skill and no memories.

Qwen Code:

```bash
qwen extensions update beads-superpowers
```

- Cursor: use its Marketplace page.
- OpenCode: restart it. If nothing changes, clear its package cache.
- `npx`: run the install command again.

## Remove

Claude Code:

```bash
claude plugin uninstall beads-superpowers@beads-superpowers-marketplace
```

Grok Build:

```bash
grok plugin uninstall beads-superpowers
```

Muse:

```bash
muse plugins remove beads-superpowers
```

Qwen Code:

```bash
qwen extensions uninstall beads-superpowers
```

- OpenCode: delete the line from `opencode.json`.
- Other agents: use the agent's own plugin command.

Your tasks and memories stay in each project's `.beads/` folder.

## If it fails

**The terminal says "command not found" for bd.** Install bd, step 1.

**There are no skills in the list.** Update the plugin, then start a new session.

**"bd refuses this project's database".** [Upgrade the database](docs/guides/upgrade.md).

**The same context comes twice.** Remove bd's own start hook:

```bash
bd setup claude --remove
```

**You once used the `curl` installer.** [Remove what it left](docs/guides/leave-the-old-installer.md). It misses the security fix.

More in [problems and fixes](docs/reference/problems-and-fixes.md).
