# Workspace safety

The workspace holds unscrubbed transcript data. These checks keep it out of
any git work tree and keep the backstop scan from skipping a file. SKILL.md
step 2 and the Backstop scan rule point here.

## Inside a git work tree?

Run both checks on the workspace directory `<dir>`, an absolute path, before
any write into it. Either one saying inside means inside: refuse and ask your partner for another location.

1. **git**, with the variables that redirect repository discovery unset. A
   git hook sets `GIT_DIR`, and `GIT_CEILING_DIRECTORIES` stops the upward
   search, so either can make an in-repo path answer "not a git repository":

   ```bash
   env -u GIT_DIR -u GIT_WORK_TREE -u GIT_COMMON_DIR -u GIT_INDEX_FILE -u GIT_CEILING_DIRECTORIES GIT_DISCOVERY_ACROSS_FILESYSTEM=1 git -C "<dir>" rev-parse --is-inside-work-tree
   ```

   Only a `not a git repository` error means outside; `true`, `false` or
   any other error counts as inside. Without git, skip this check; the
   `.git` check alone decides.

2. **A `.git` entry** in `<dir>` or any ancestor: a directory (a repository)
   or a file (a linked worktree or a submodule).

   ```bash
   d="<dir>"; while :; do if [ -e "$d/.git" ] || [ -L "$d/.git" ]; then echo inside; break; fi; if [ "$d" = / ]; then echo outside; break; fi; d="$(dirname "$d")"; done
   ```

   Only `outside` means outside.

   Without a shell, Read `<d>/.git` for `<dir>` and each ancestor up to `/`. Only a file-does-not-exist error at every level means outside.
   Content (a worktree's `gitdir:` line), an is-a-directory error (`EISDIR`, a repository) or any other answer, such as a refused permission or an empty-file notice,
   means inside. Never use Glob for this: it lists files, so a `.git` directory never appears.

A bare repository that tracks your home directory (dotfiles) leaves no `.git`
for either check to find. The `.gitignore` containing `*` that step 2 writes into the workspace covers that case.

## Backstop scan without ignore rules

An ignore file can hide a file from a search, and the search then reports no
hit for a file it never read. ripgrep, and the Grep tool built on it, honours
`.gitignore` inside a git repository and `.ignore` anywhere; a harness can
also wrap the shell's `grep` in a search that honours `.gitignore`. The
workspace's own `.gitignore` containing `*` is such a file.

With a shell, scan with the system grep, which reads no ignore file;
`command` bypasses a wrapper function, and `-e` keeps a pattern that starts
with `-` from reading as an option. Write a leading `~` as `$HOME`; for a
location outside your home directory, set `W` to its absolute path. Name
only the directories that exist; an error means not CLEAN.

```bash
W="$HOME/<workspace path after ~/>"
command grep -rnE -e '<pattern>' "$W/issue" "$W/bundle"
```

Without a shell, Grep the same directories for `.` with files-with-matches output and check that every file in the scrub log's file list, and every file you wrote, is listed.
Grep a file missing from that list by its own path, for `.` and for the
backstop pattern: ripgrep searches a path it is given even when an ignore
rule matches it. If it is still not listed for `.`, the scan is not CLEAN.
