# Installing beads-superpowers for OpenCode

## Prerequisites

- [OpenCode.ai](https://opencode.ai) installed
- `bd` (beads) CLI — `npm install -g --allow-scripts=@beads/bd @beads/bd` (v1.4.0 or newer) — required for persistent task memory

## Installation

Add beads-superpowers to your `opencode.json` (global or project-level). OpenCode 1 reads `plugin`:

```json
{
  "plugin": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git"]
}
```

OpenCode 2.0.4 or newer reads `plugins`, with an "s":

```json
{
  "plugins": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git"]
}
```

With the wrong name, OpenCode shows no error and loads nothing. To use a local copy, give OpenCode 2 the full path of the folder that holds `index.js`.

Restart OpenCode. The plugin installs through OpenCode's plugin manager and
registers all skills.

Verify by asking: "Tell me about your superpowers"

OpenCode uses its own plugin install. If you also use Claude Code, Codex, or
another harness, install beads-superpowers separately for each one.

## Migrating from the installer copy-mode (pre-0.12)

Earlier releases installed OpenCode support by copying files. If you used the
old scripted installer before 0.12, remove the old copies to avoid double
injection once the git plugin is active:

```bash
rm -f ~/.config/opencode/plugins/beads-superpowers-plugin.ts
rm -f ~/.config/opencode/hooks/session-start
```

For the copied skills (superseded by the plugin's auto-registered skills), run
the read-only listing in
[Leave the old installer](../docs/guides/leave-the-old-installer.md#2-list-the-old-skills):
it checks `~/.config/opencode/skills/` too and marks each folder `ours` or
`not ours`. Delete only the folders it marks `ours`. Never delete from that
folder by name alone: you may have skills of your own with the same names.

## Usage

Use OpenCode's native `skill` tool:

```text
use skill tool to list skills
use skill tool to load brainstorming
```

## Updating

OpenCode installs beads-superpowers through a git-backed package spec. Some
OpenCode and Bun versions pin that resolved git dependency in a lockfile or
cache, so a restart may not pick up the newest beads-superpowers commit. If
updates do not appear, clear OpenCode's package cache or reinstall the plugin.

To pin a specific version, append a `#vX.Y.Z` ref (substitute a real release
tag). OpenCode 2 needs v0.18.0 or newer:

```json
{
  "plugin": ["beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git#vX.Y.Z"]
}
```

## Troubleshooting

### Plugin not loading

1. Check logs: `opencode run --print-logs "hello" 2>&1 | grep -i beads-superpowers`
2. Verify the plugin line in your `opencode.json`
3. Check the name: `plugin` for OpenCode 1, `plugins` for OpenCode 2
4. If OpenCode 1 hangs on its first start with a plugin, stop it and start it
   again. Version 1.19.6 can do this with any plugin

### Windows install issues

Some Windows OpenCode builds have upstream installer issues with git-backed
plugin specs, including cache paths for `git+https` URLs and Bun not finding
`git.exe` even when it works in a normal terminal. If OpenCode cannot install
the plugin, try installing with system npm and pointing OpenCode at the local
package:

```powershell
npm install beads-superpowers@git+https://github.com/DollarDill/beads-superpowers.git --prefix "$HOME\.config\opencode"
```

Then use the installed package path in `opencode.json`:

```json
{
  "plugin": ["~/.config/opencode/node_modules/beads-superpowers"]
}
```

### Skills not found

1. Use `skill` tool to list what's discovered
2. Check that the plugin is loading (see above)

### Tool mapping

See skills/using-superpowers/references/opencode-tools.md — note this plugin
tracks ALL tasks with the bd (beads) CLI, not the todo tools.

## Getting Help

- Report issues: <https://github.com/DollarDill/beads-superpowers/issues>
- Full documentation: <https://github.com/DollarDill/beads-superpowers>
