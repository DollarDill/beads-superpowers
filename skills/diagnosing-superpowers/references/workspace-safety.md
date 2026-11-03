# Workspace safety

The workspace holds unscrubbed transcript data. These checks keep it out of
any git work tree and keep the backstop scan from skipping a file. SKILL.md
step 2 and the Backstop scan rule point here.

## Inside a git work tree?

Run both checks on the workspace directory `<dir>`, an absolute path, before
any write into it. Either one saying inside means inside: refuse and ask your partner for another location.

1. **git**, with an empty environment. A git hook sets `GIT_DIR`;
   `GIT_CEILING_DIRECTORIES`, `GIT_OBJECT_DIRECTORY`,
   `GIT_ALTERNATE_OBJECT_DIRECTORIES` and other `GIT_*` variables can each
   make an in-repo path answer "not a git repository". `env -i` drops them
   all and keeps the message untranslated:

   ```bash
   env -i GIT_DISCOVERY_ACROSS_FILESYSTEM=1 "$(command -v git)" -C "<dir>" rev-parse --is-inside-work-tree
   ```

   Only a `not a git repository` error means outside; `true`, `false` or
   any other error counts as inside. Without git, skip this check; the
   `.git` check alone decides.

2. **A `.git` entry** in `<dir>` or any ancestor of its real path: a
   directory (a repository) or a file (a linked worktree or a submodule).
   The walk resolves symlinks first (`cd -P`, `pwd -P`), because git tracks
   the real path: `<dir>` written through a symlink into a repository is
   inside. The `-ef` test catches a real path that command substitution
   changed (a trailing newline). A path containing a newline or any other control character means inside.

   ```bash
   r="$(cd -P -- "<dir>" && pwd -P)"; case "<dir>$r" in *[[:cntrl:]]*) echo inside ;; *) if [ -z "$r" ] || ! [ "$r" -ef "<dir>" ]; then echo inside; else d="$r"; while :; do if [ -e "$d/.git" ] || [ -L "$d/.git" ]; then echo inside; break; fi; if [ "$d" = / ]; then echo outside; break; fi; d="$(dirname "$d")"; done; fi ;; esac
   ```

   Only `outside` means outside.

   Without a shell, Read `<d>/.git` for `<dir>` and each ancestor up to `/`. Only a file-does-not-exist error at every level means outside.
   Content (a worktree's `gitdir:` line), an is-a-directory error (`EISDIR`, a repository) or any other answer, such as a refused permission or an empty-file notice,
   means inside. Never use Glob for this: it lists files, so a `.git` directory never appears.
   A path with a control character means inside here too.
   Without a shell you cannot resolve symlinks, so this walk sees the path only as written; the `.gitignore` containing `*` that step 2 writes into every new `<session-id>/` is the defence for a symlink into a repository.
   Residual: git still honours a forced `git add -f`, and the files sit inside that repository's directory.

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

## No symlinks in issue/ or the bundle

`grep -r` does not follow a symlink, but `zip -r` stores the content it
points to, so a symlink to a file holding a secret would ship unscanned.
With `W` set as above, run this before the backstop scan, before showing
anything and before archiving:

```bash
command find "$W/issue" "$W/bundle" -type l
```

Any output or any error means refuse: do not scan, show or archive until your partner removes the symlink or you rebuild the directory.
Name only the directories that exist.

Without a shell you cannot see symlinks: scan, show and hand over only an issue/ or bundle/ this run created or emptied, holding only files you or the scrubber wrote with a file tool; anything else means refuse.
