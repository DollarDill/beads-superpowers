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

Find your agent, and run its commands.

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

Add this to `opencode.json`, then restart OpenCode:

```json
{
  "plugin": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git"]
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

### Hermes Agent

```bash
hermes plugins install DollarDill/beads-superpowers
```

### Kimi Code

```text
/plugins install https://github.com/DollarDill/beads-superpowers
/new
```

### Pi

```bash
pi install git:github.com/DollarDill/beads-superpowers
```

### Any other agent

This adds the skills only:

```bash
npx skills add DollarDill/beads-superpowers -g --copy -y
```

For your memories too, run `bd setup claude` on Claude Code.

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

- Cursor: use its Marketplace page.
- OpenCode: restart it. If nothing changes, clear its package cache.
- `npx`: run the install command again.

## Remove

Claude Code:

```bash
claude plugin uninstall beads-superpowers@beads-superpowers-marketplace
```

- OpenCode: delete the line from `opencode.json`.
- Other agents: use the agent's own plugin command.

Your tasks and memories stay in each project's `.beads/` folder.

## If it fails

| You see | Do this |
|---|---|
| `bd: command not found` | Install bd, step 1 |
| No skills in the list | Update the plugin, then start a new session |
| "bd refuses this project's database" | [Upgrade the database](docs/guides/upgrade.md) |
| The same context twice | [Remove bd's own start hook](docs/reference/problems-and-fixes.md#remove-bds-own-start-hook) |
| You once used the `curl` installer | [Remove what it left](docs/guides/leave-the-old-installer.md). It misses the security fix |

More in [problems and fixes](docs/reference/problems-and-fixes.md).
