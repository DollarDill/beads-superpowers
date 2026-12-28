#!/bin/sh
# The Unix half of run-hook.cmd, which reads it into its own shell: $0 is the launcher.
#
# Run the named script with a bash that never comes from the project.
# An empty or relative PATH entry (or PATH="") makes a command lookup search
# the current directory, which for a hook is an untrusted project, and Claude
# Code can spawn hooks with a broken or empty PATH (anthropics/claude-code#43127).
# POSIX sh, because this half also runs under dash (Linux /bin/sh).
# 1. Clean PATH before any lookup, with hooks/session-start's rule: keep
#    absolute entries, map ~ and ~/x to $HOME when $HOME is absolute, drop
#    everything else, and fall back to /usr/bin:/bin.
# 2. Walk that PATH in order and use the first <entry>/bash that passes the
#    check below, else $BASH if it passes, taking each only when it is
#    absolute, has no . or .. component and does not pass through the cwd
#    as written (the signatures of a relative PATH entry), and lies outside
#    both the current directory tree and the project root
#    (CLAUDE_PROJECT_DIR, else CURSOR_PROJECT_DIR; with neither set, the
#    highest .git ancestor of the cwd; the cwd can be a subdirectory of it),
#    and not this launcher. "Inside" is decided by file identity, not by
#    path spelling (bsp_within). A root variable that is relative or unresolvable
#    refuses it. The cleaned PATH can still hold an absolute entry inside
#    the project (<proj>/node_modules/.bin, direnv PATH_add), so each PATH
#    bash gets the same check as $BASH, and a refused one does not stop the
#    walk: a real bash further down PATH is still found.
#    $BASH alone is not safe: dash leaves it unset, bash fills it by a PATH
#    search that can land in the cwd, and an ENOEXEC fallback (a harness
#    execing this shebang-less file) sets it to this launcher, which would
#    re-exec itself forever.
# 3. No usable bash: exit 0 silently, as the Windows half does.
bsp_safe_path=""
bsp_old_ifs=$IFS
IFS=:
set -f
for bsp_p in ${PATH:-}; do
  # shellcheck disable=SC2088 # matches literal ~ entries, mapped to $HOME here
  case "$bsp_p" in
    /*) ;;
    "~"|"~/"*)
      case "${HOME:-}" in
        /*) bsp_p="${HOME}${bsp_p#\~}" ;;
        *) continue ;;
      esac ;;
    *) continue ;;
  esac
  bsp_safe_path="${bsp_safe_path:+$bsp_safe_path:}$bsp_p"
done
set +f
IFS=$bsp_old_ifs
PATH="${bsp_safe_path:-/usr/bin:/bin}"; export PATH

# Split $0 on its last / or \ (cmd passes Windows paths) instead of calling
# dirname.
case "$0" in
  */*|*\\*) SCRIPT_DIR="$(cd "${0%[/\\]*}" && pwd)" ;;
  *) SCRIPT_DIR="$(pwd)" ;;
esac

# bsp_within <path> <dir>: succeeds when <path> or one of its ancestors, up
# to /, is the same directory as <dir>. Compared by identity (test -ef: device
# and inode), never by spelling: on a case- or normalisation-insensitive
# filesystem (the macOS APFS default) one directory has many spellings, and
# $PWD, a PATH entry and a root variable can each use a different one.
bsp_within() {
  bsp_w=$1
  while :; do
    if [ "$bsp_w" -ef "$2" ]; then return 0; fi
    case $bsp_w in */*[!/]*) ;; *) return 1 ;; esac
    bsp_w=${bsp_w%/*}
    if [ -z "$bsp_w" ]; then bsp_w=/; fi
  done
}

# bsp_outside <bash>: succeeds when the candidate passes the containment in
# step 2. Applied to each PATH bash and to $BASH alike; the comments inside
# say $BASH for either.
bsp_outside() {
  # A . or .. component is the signature of a relative PATH entry: bash
  # records its lookup unnormalised (<cwd>/../bash), which can land above or
  # beside a root that is just the cwd. Refuse it, whatever the root.
  case "$1" in
    */./*|*/../*|*/.|*/..) ;;
    /*)
      # Compare physical paths: $BASH and $PWD can name the same place through
      # different symlinks. cd -P hands the path to chdir unchanged, so the
      # kernel resolves it as exec will: a symlink before the ".." after it
      # (a plain cd would cancel lnk/.. as text first).
      bsp_cwd=$(pwd -P 2>/dev/null) || bsp_cwd=""
      # The root is CLAUDE_PROJECT_DIR, else CURSOR_PROJECT_DIR. Either one
      # set but not absolute, or a named root that does not resolve: refuse.
      bsp_ok=1
      bsp_root=""
      case "${CLAUDE_PROJECT_DIR:-}" in
        "") ;;
        /*) bsp_root=$CLAUDE_PROJECT_DIR ;;
        *) bsp_ok=0 ;;
      esac
      case "${CURSOR_PROJECT_DIR:-}" in
        "") ;;
        /*) if [ -z "$bsp_root" ]; then bsp_root=$CURSOR_PROJECT_DIR; fi ;;
        *) bsp_ok=0 ;;
      esac
      # A $BASH whose path, read literally, passes through the cwd came from a
      # relative PATH entry, symlinked or not: bash builds it as
      # $PWD/<entry>/bash. Refuse it when any literal ancestor of it is the
      # cwd, however $PWD spells the cwd (symlinks, //, /./, letter case),
      # whatever the root. Accepted over-refusal: a real bash reached through
      # a symlink under the cwd (cwd = $HOME, ~/.nix-profile/bin/bash) is
      # refused.
      if bsp_within "${1%/*}" .; then bsp_ok=0; fi
      if [ -n "$bsp_root" ]; then
        bsp_root=$(cd -P "$bsp_root/" 2>/dev/null && pwd -P) || bsp_root=""
        if [ -z "$bsp_root" ]; then bsp_ok=0; fi
      elif [ "$bsp_ok" = 1 ]; then
        # No root variable (Codex sets none): the root is the highest
        # ancestor of the cwd holding a .git entry, else the cwd. Highest,
        # not nearest, so a .git the project plants deeper cannot shrink it.
        bsp_root=$bsp_cwd
        bsp_d=$bsp_cwd
        while [ -n "$bsp_d" ]; do
          if [ -e "${bsp_d%/}/.git" ]; then bsp_root=$bsp_d; fi
          if [ "$bsp_d" = / ]; then break; fi
          bsp_d=${bsp_d%/*}
          if [ -z "$bsp_d" ]; then bsp_d=/; fi
        done
      fi
      bsp_bash_dir=$(cd -P "${1%/*}/" 2>/dev/null && pwd -P) || bsp_bash_dir=""
      # Inside the cwd tree or the root: some ancestor of the physical
      # directory is the cwd or the root itself, by identity.
      if [ "$bsp_ok" = 1 ] && [ -n "$bsp_cwd" ] && [ -n "$bsp_root" ] && [ -n "$bsp_bash_dir" ]; then
        if bsp_within "$bsp_bash_dir" . || bsp_within "$bsp_bash_dir" "$bsp_root"; then
          :
        elif [ ! "$1" -ef "${SCRIPT_DIR}/${0##*[/\\]}" ]; then
          return 0
        fi
      fi ;;
  esac
  return 1
}

bsp_bash=""
IFS=:
set -f
for bsp_p in $PATH; do
  IFS=$bsp_old_ifs
  set +f
  bsp_c="${bsp_p%/}/bash"
  if [ -f "$bsp_c" ] && [ -x "$bsp_c" ] && bsp_outside "$bsp_c"; then
    bsp_bash=$bsp_c
    break
  fi
done
set +f
IFS=$bsp_old_ifs
# shellcheck disable=SC3028 # only bash sets $BASH; in any other shell it is empty and refused
if [ -z "$bsp_bash" ] && bsp_outside "${BASH:-}"; then
  # shellcheck disable=SC3028
  bsp_bash=$BASH
fi
if [ -z "$bsp_bash" ]; then
  exit 0
fi

SCRIPT_NAME="$1"
shift
exec "$bsp_bash" "${SCRIPT_DIR}/${SCRIPT_NAME}" "$@"
