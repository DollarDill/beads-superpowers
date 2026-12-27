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

If you have an older bd with a database in use, [upgrade it safely](docs/en/guides/upgrade.md) instead.

## 2. Add the plugin

Find your agent, and run its command.

| Agent | Run this | We test it |
|---|---|---|
| Claude Code | `claude plugin marketplace add DollarDill/beads-superpowers`<br>`claude plugin install beads-superpowers@beads-superpowers-marketplace` | Yes |
| Codex | `codex plugin marketplace add DollarDill/beads-superpowers`<br>`codex plugin install beads-superpowers@beads-superpowers-marketplace` | Yes |
| OpenCode | Add a line to `opencode.json`, [shown below](#opencode) | Yes |
| Cursor | In Cursor Agent: `/add-plugin beads-superpowers` | No |
| Gemini CLI | `gemini extensions install https://github.com/DollarDill/beads-superpowers` | No |
| GitHub Copilot CLI, 1.0.11 or newer | `copilot plugin marketplace add DollarDill/beads-superpowers`<br>`copilot plugin install beads-superpowers@beads-superpowers-marketplace` | No |
| Kimi Code | `/plugins install https://github.com/DollarDill/beads-superpowers`, then `/new` | No |
| Devin CLI | `devin plugins install DollarDill/beads-superpowers` | No |
| Hermes Agent | `hermes plugins install DollarDill/beads-superpowers` | No |
| Antigravity | `agy plugin install https://github.com/DollarDill/beads-superpowers` | No |
| Factory Droid | `droid plugin marketplace add https://github.com/DollarDill/beads-superpowers`<br>`droid plugin install beads-superpowers@beads-superpowers-marketplace` | No |
| Pi | `pi install git:github.com/DollarDill/beads-superpowers` | No |
| Any other agent | `npx skills add DollarDill/beads-superpowers -g --copy -y`<br>Skills only. For your memories too, run `bd setup claude` on Claude Code | No |

"No" means that the setup is checked, but nobody has run a full session on it. [Tell us](https://github.com/DollarDill/beads-superpowers/issues) if it fails.

### OpenCode

Add this to `opencode.json`, then restart OpenCode:

```json
{
  "plugin": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git"]
}
```

## 3. Set up each project

```bash
cd your-project
bd init --skip-agents
```

The flag stops bd from writing its own agent files. The plugin gives your agent that context.

Your tasks stay on this machine. To use them on another one, [share the database](docs/en/guides/share-one-database.md).

## 4. Check that it works

Start a new session and run the `getting-up-to-speed` skill. On Claude Code:

```text
/beads-superpowers:getting-up-to-speed
```

On another agent, ask it to use the `getting-up-to-speed` skill. You get a report of where the project stands.

Run it at the start of every session.

## Update

| Agent | Run this |
|---|---|
| Claude Code | `claude plugin marketplace update beads-superpowers-marketplace`<br>`claude plugin update beads-superpowers@beads-superpowers-marketplace` |
| Codex | `codex plugin marketplace update beads-superpowers-marketplace` |
| GitHub Copilot CLI | `copilot plugin update beads-superpowers` |
| Cursor | Use its Marketplace page |
| OpenCode | Restart it. If nothing changes, clear its package cache |
| npx | Run the install command again |

## Remove

- Claude Code: `claude plugin uninstall beads-superpowers@beads-superpowers-marketplace`
- OpenCode: delete the line from `opencode.json`
- Other agents: use the agent's own plugin command

Your tasks and memories stay in each project's `.beads/` folder.

## If it fails

| You see | Do this |
|---|---|
| `bd: command not found` | Install bd, step 1 |
| No skills in the list | Update the plugin, then start a new session |
| "bd refuses this project's database" | [Upgrade the database](docs/en/guides/upgrade.md) |
| The same context twice | `bd setup claude --remove` |
| You once used the `curl` installer | [Remove what it left](docs/en/guides/leave-the-old-installer.md). It misses the security fix |

More in [problems and fixes](docs/en/reference/problems-and-fixes.md).
