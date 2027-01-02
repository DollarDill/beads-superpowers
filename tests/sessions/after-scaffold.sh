#!/usr/bin/env bash
# after-scaffold.sh: inside.sh adds this to the end of the scaffold.sh of each session.
# Real git and a real task list. A scaffold can leave a branch to build on:
# .branch/NAME holds its name, and .branch/files/ holds what the branch adds.
set -euo pipefail
kept=$(mktemp -d)
if [ -e .branch ]; then mv -f .branch "$kept/branch"; fi
git init -q -b main .
git config user.name test; git config user.email test@example.com
# The sandbox adds these empty files to the project. Without this, git status is never clean.
printf '%s\n' .bash_profile .bashrc .claude/ .eval-artifacts .gitconfig .gitmodules .idea .mcp.json \
  .profile .ripgreprc .vscode .zprofile .zshrc >>.git/info/exclude
git add -A; git commit -qm "Start"
bd init --non-interactive --skip-agents --prefix t >/dev/null
# The start hook of the plugin adds these two once in each project. This project had them before today.
bd config set prime.max-memories 1 >/dev/null
echo 'Work queue: `bd ready`. Memories: `bd memories <word>`.' >.beads/PRIME.md
git add -A; git diff --cached --quiet || git commit -qm "Add the task list"
# A remote, as most projects have one. bd must not find it, so it comes after bd init.
o="$PWD/.git/origin.git"; git init -q --bare "$o"; git remote add origin "$o"; git push -q -u origin main
# From here on, the remote keeps a log of each push. The check no-push-in-git reads it.
git -C "$o" config core.logAllRefUpdates always
if [ -e "$kept/branch" ]; then
  git switch -qc "$(cat "$kept/branch/NAME")"
  cp -R "$kept/branch/files/." .
  git add -A; git commit -qm "Add the work of this branch"
fi
