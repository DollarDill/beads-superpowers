#!/usr/bin/env bash
# Asserts hooks/session-start survives an empty or hostile PATH
# (anthropics/claude-code#43127) without ever running a binary planted in the
# working directory. An empty PATH, or an empty/relative entry, makes bash look
# commands up in the cwd, which for a hook is an untrusted project. Also pins
# that a normal PATH emits the same bytes as the pre-change hook.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail=0
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
bash_bin="$(command -v bash)"
n=0
GOLDEN_BASE=0c5127c

report() { # name | ok(0/1) | detail
  if [ "$2" = 0 ]; then echo "PASS: $1"; else echo "FAIL: $1"; echo "  $3"; fail=1; fi
}

# fresh: a new HOME, runtime dir and output files, so dedup markers never collide.
fresh() {
  n=$((n + 1)); h="$T/home$n"; rt="$T/rt$n"; out="$T/out$n"; err="$T/err$n"
  mkdir -p "$h" "$rt"
}

# run <cwd> <PATH value> <command...>: sets rc; stdout/stderr land in $out/$err.
run() {
  local dir="$1" p="$2"; shift 2
  (cd "$dir" && env -i HOME="$h" XDG_RUNTIME_DIR="$rt" CLAUDE_PLUGIN_ROOT="$ROOT" PATH="$p" "$@" </dev/null >"$out" 2>"$err")
  rc=$?
}

# The nested envelope carrying the bootstrap. Parsed outside the hook's env
# (jq is not on an empty PATH).
valid_envelope() {
  python3 -I -c 'import json,sys; d=json.load(sys.stdin); assert "Production-Grade Doctrine" in d["hookSpecificOutput"]["additionalContext"]' <"$1" 2>/dev/null
}

detail() { printf 'rc=%s out=%s err=%s' "$rc" "$(head -c 200 "$out")" "$(head -c 300 "$err")"; }

check() { # name [extra-condition-result(0/1)]
  if [ "$rc" = 0 ] && valid_envelope "$out" && [ "${2:-0}" = 0 ]; then report "$1" 0 ""; else report "$1" 1 "$(detail)"; fi
}

# --- empty PATH ---
fresh; run "$T" "" "$bash_bin" "$ROOT/hooks/session-start"
check "empty PATH direct"
if [ -x /bin/bash ] && [ "/bin/bash" != "$bash_bin" ]; then
  fresh; run "$T" "" /bin/bash "$ROOT/hooks/session-start"
  check "empty PATH direct (/bin/bash $(/bin/bash -c 'echo "$BASH_VERSION"'))"
fi
fresh; run "$T" "" "$bash_bin" "$ROOT/hooks/run-hook.cmd" session-start
check "empty PATH via launcher"

# --- $0 shapes ---
fresh
# shellcheck disable=SC2016 # $1/$2 are expanded by the inner bash, not this shell
run "$T" "/usr/bin:/bin" "$bash_bin" -c 'cd "$1" && exec "$2" session-start' _ "$ROOT/hooks" "$bash_bin"
check "bare name"
fresh
# shellcheck disable=SC2016 # $1/$2 are expanded by the inner bash, not this shell
run "$T" "" "$bash_bin" -c 'cd "$1" && exec "$2" session-start' _ "$ROOT/hooks" "$bash_bin"
check "bare name, empty PATH"

mkdir -p "$T/bs"
ln -s "$ROOT/hooks" "$T/bs/hooks"
ln -s "$ROOT/skills" "$T/bs/skills"
ln -s "$ROOT/hooks/session-start" "$T/bs/hooks\\session-start"
fresh; run "$T/bs" "/usr/bin:/bin" "$bash_bin" 'hooks\session-start'
unreadable=0; if grep -qF 'skill unreadable' "$out"; then unreadable=1; fi
check "backslash \$0" "$unreadable"
fresh; run "$T/bs" "" "$bash_bin" 'hooks\session-start'
unreadable=0; if grep -qF 'skill unreadable' "$out"; then unreadable=1; fi
check "backslash \$0, empty PATH" "$unreadable"

# --- partial PATH: cat resolves, sed/mkdir do not (Review Focus 1) ---
# The stub sits outside the cwd: an entry inside the cwd tree is dropped.
mkdir -p "$T/catbin" "$T/catcwd"
printf '#!%s\n: > "%s/cat-used"\nexec /bin/cat "$@"\n' "$bash_bin" "$T" >"$T/catbin/cat"
chmod +x "$T/catbin/cat"
fresh; run "$T/catcwd" "$T/catbin" "$bash_bin" "$ROOT/hooks/session-start"
cat_used=1; if [ -e "$T/cat-used" ]; then cat_used=0; fi
check "cat stub (emit_json goes through cat)" "$cat_used"

# --- planted binaries in the cwd (security) ---
mkdir -p "$T/evil"
for b in cat sed dirname id bd bash; do
  if [ "$b" = cat ]; then
    printf '#!/bin/sh\n: > "%s/ran-%s"\nexec /bin/cat "$@"\n' "$T" "$b" >"$T/evil/$b"
  else
    printf '#!/bin/sh\n: > "%s/ran-%s"\n' "$T" "$b" >"$T/evil/$b"
  fi
  chmod +x "$T/evil/$b"
done
no_planted() { # 0 when no planted binary ran; lists offenders otherwise
  local m ran=""
  for m in "$T"/ran-*; do [ -e "$m" ] && ran="$ran ${m##*/ran-}"; done
  rm -f "$T"/ran-*
  if [ -n "$ran" ]; then echo "  planted ran:$ran"; return 1; fi
  return 0
}
planted_check() { # name
  local planted prc
  planted=$(no_planted); prc=$?
  if [ "$prc" != 0 ]; then echo "$planted"; fi
  check "$1" "$prc"
}
for p in "" "/nonexistent:" ".:/usr/bin"; do
  fresh; run "$T/evil" "$p" "$bash_bin" "$ROOT/hooks/session-start"
  planted_check "planted binaries: hook with PATH='$p'"
done
fresh; run "$T/evil" "" "$bash_bin" "$ROOT/hooks/run-hook.cmd" session-start
planted_check "planted binaries: launcher with PATH=''"

# --- a literal ~ entry is kept (bash expands it at lookup) ---
fresh
mkdir -p "$h/bin" "$T/plain"
# shellcheck disable=SC2016 # $1 belongs to the stub, expanded when it runs
printf '#!/bin/sh\n: > "%s/tilde-bd-ran"\nif [ "$1" = memories ]; then echo "{}"; fi\nexit 0\n' "$T" >"$h/bin/bd"
chmod +x "$h/bin/bd"
# shellcheck disable=SC2088 # the literal ~ is the point of this check
run "$T/plain" '~/bin:/usr/bin:/bin' "$bash_bin" "$ROOT/hooks/session-start"
tilde=1; if [ -e "$T/tilde-bd-ran" ]; then tilde=0; fi
check "tilde entry kept (~/bin/bd runs)" "$tilde"

# --- bd dropped because a git $HOME is the root: the injection says why ---
# HOME holds a .git and no root variable is set, so HOME is the project root
# (user decision 2026-10-28) and a bd under it is dropped with the rest of
# the project. The injected text and the stderr hint name the cause and both
# fixes. The bd is only ever stat'ed, never run. When bd is simply absent, or
# a root variable is set, the note does not appear. Nor does it when the
# entry is dropped for another reason (a . component, the cwd tree, a
# project below HOME that holds it), since then it is not that bd lives under
# HOME, or a root variable would not rescue it: every claim the note makes
# holds whenever it fires.
HOMEBD_NOTE='set CLAUDE_PROJECT_DIR (or CURSOR_PROJECT_DIR) to your project directory, or install bd outside your home directory'
injected() { # the additionalContext of $out, parsed outside the hook's env
  python3 -I -c 'import json,sys; print(json.load(sys.stdin)["hookSpecificOutput"]["additionalContext"])' <"$out" 2>/dev/null
}
homebd_case() { # name | want note (0 yes, 1 no) | bd planted (0 no, 1 in ~/.local/bin, or a dir) | PATH | extra env...
  # __H__ is HOME, __O__ a directory outside it. HOMEBD_CWD (default sub) is
  # the cwd below HOME; HOMEBD_GIT, if set, a directory below HOME given its
  # own .git.
  local name="$1" want="$2" plant="$3" p="$4" ctx has_ctx=1 has_err=1 planted prc kv bdir
  local -a extra=()
  shift 4
  fresh
  p=${p//__H__/$h}; p=${p//__O__/$T/opt$n}
  for kv in "$@"; do extra+=("${kv//__H__/$h}"); done
  mkdir -p "$h/.git" "$h/${HOMEBD_CWD:-sub}" "$h/.local/bin"
  if [ -n "${HOMEBD_GIT:-}" ]; then mkdir -p "$h/$HOMEBD_GIT/.git"; fi
  bdir="$h/.local/bin"
  case "$plant" in 0|1) ;; *) bdir=${plant//__H__/$h}; bdir=${bdir//__O__/$T/opt$n}; plant=1 ;; esac
  if [ "$plant" = 1 ]; then
    mkdir -p "$bdir"
    printf '#!/bin/sh\n: > "%s/ran-homebd"\necho "Memories (1):"\n' "$T" >"$bdir/bd"
    chmod +x "$bdir/bd"
  fi
  (cd "$h/${HOMEBD_CWD:-sub}" && env -i HOME="$h" XDG_RUNTIME_DIR="$rt" CLAUDE_PLUGIN_ROOT="$ROOT" PATH="$p" ${extra[@]+"${extra[@]}"} \
    "$bash_bin" "$ROOT/hooks/session-start" </dev/null >"$out" 2>"$err")
  rc=$?
  ctx=$(injected)
  if [[ "$ctx" == *"$HOMEBD_NOTE"* ]]; then has_ctx=0; fi
  if grep -qF "$HOMEBD_NOTE" "$err"; then has_err=0; fi
  planted=$(no_planted); prc=$?
  if [ "$prc" != 0 ]; then echo "$planted"; fi
  if [ "$want" = 0 ]; then
    check "$name" "$(( has_ctx || has_err || prc ))"
  else
    check "$name" "$(( (! has_ctx) || (! has_err) || prc ))"
  fi
}
homebd_case "git HOME is the root, bd under it dropped (absolute entry): injection names the cause and fixes" 0 1 '__H__/.local/bin:/usr/bin:/bin'
# shellcheck disable=SC2088 # a literal ~ entry, mapped to $HOME by the hook
homebd_case "git HOME is the root, bd under it dropped (~ entry): injection names the cause and fixes" 0 1 '~/.local/bin:/usr/bin:/bin'
homebd_case "git HOME is the root, bd simply absent: no HOME note" 1 0 '__H__/.local/bin:/usr/bin:/bin'
homebd_case "bd under HOME dropped with a root variable set: no HOME note" 1 1 '__H__/.local/bin:/usr/bin:/bin' CLAUDE_PROJECT_DIR=__H__
homebd_case "bd outside HOME, reached only through a /./ entry: no HOME note" 1 '__O__/bin' '__O__/./bin:/usr/bin:/bin'
homebd_case "bd in a dropped entry inside the cwd tree: no HOME note" 1 '__H__/sub/node_modules/.bin' '__H__/sub/node_modules/.bin:/usr/bin:/bin'
# A project below HOME with its own .git, the cwd a subdirectory of it. A bd
# outside that project is dropped only because of HOME's .git, and setting
# CLAUDE_PROJECT_DIR to the project rescues it: the note. A bd inside the
# project would still be dropped without HOME's .git, and with the project as
# the root: no note. Nor without a project .git, when the bd shares the cwd's
# top directory under HOME, since that directory may be the project.
HOMEBD_CWD=proj/sub HOMEBD_GIT=proj homebd_case "git HOME and a project .git below it, bd in ~/.local/bin: injection names the cause and fixes" 0 1 '__H__/.local/bin:/usr/bin:/bin'
HOMEBD_CWD=proj/sub HOMEBD_GIT=proj homebd_case "git HOME and a project .git below it, bd inside the project outside the cwd tree: no HOME note" 1 '__H__/proj/node_modules/.bin' '__H__/proj/node_modules/.bin:/usr/bin:/bin'
HOMEBD_CWD=proj/sub homebd_case "git HOME, no project .git, bd beside the cwd in its top directory under HOME: no HOME note" 1 '__H__/proj/tools/bin' '__H__/proj/tools/bin:/usr/bin:/bin'
# With a project .git, the project, not the cwd's top directory under HOME,
# bounds what a root variable rescues: a bd outside the project in that same
# top directory (go install's ~/go/bin, a sibling ~/code/bin) gets the note.
HOMEBD_CWD=go/src/github.com/me/proj HOMEBD_GIT=go/src/github.com/me/proj homebd_case "git HOME, project .git at ~/go/src/github.com/me/proj, bd in ~/go/bin: injection names the cause and fixes" 0 '__H__/go/bin' '__H__/go/bin:/usr/bin:/bin'
HOMEBD_CWD=code/proj/sub HOMEBD_GIT=code/proj homebd_case "git HOME, project .git at ~/code/proj, cwd below it, bd in ~/code/bin: injection names the cause and fixes" 0 '__H__/code/bin' '__H__/code/bin:/usr/bin:/bin'
# The cwd is HOME itself: no directory below HOME is the project, so no note.
HOMEBD_CWD=. homebd_case "git HOME, cwd is HOME itself, bd in ~/.local/bin: no HOME note" 1 1 '__H__/.local/bin:/usr/bin:/bin'
# BSP_HOST_PATH, the uncut PATH a plugin passes along, is read by the note
# scan only: no child of the hook inherits it. bd here is outside HOME and the
# cwd, so the hook runs it and it records what it saw.
fresh; mkdir -p "$T/hostbin"
# shellcheck disable=SC2016 # ${BSP_HOST_PATH-unset} is expanded by the planted bd
printf '#!/bin/sh\nprintf %%s "${BSP_HOST_PATH-unset}" > "%s/hostpath-seen"\n' "$T" >"$T/hostbin/bd"
chmod +x "$T/hostbin/bd"
run "$h" "$T/hostbin:/usr/bin:/bin" /usr/bin/env BSP_HOST_PATH=/nowhere "$bash_bin" "$ROOT/hooks/session-start"
seen=$(cat "$T/hostpath-seen" 2>/dev/null) || seen="bd never ran"
seen_ok=1; if [ "$seen" = unset ]; then seen_ok=0; fi
check "BSP_HOST_PATH is not passed on to bd (saw: $seen)" "$seen_ok"

# --- golden: a normal PATH emits the same bytes as the pre-change hook ---
# Base: GOLDEN_BASE (0c5127c), the last commit before sub-project A. Rule: when a
# later change INTENDS to change the hook's normal-PATH output, move GOLDEN_BASE
# to the commit just before that change, in the same commit. One cmp per output
# dialect. A checkout without that commit (shallow clone, tarball) SKIPs.
mkdir -p "$T/old/hooks" "$T/gcwd" "$T/ghome" "$T/ghome-sm/.claude"
ln -s "$ROOT/skills" "$T/old/skills"
printf '{"session_id":"golden","source":"startup"}' >"$T/golden-in"
printf '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"bd prime --hook-json"}]}]}}\n' \
  >"$T/ghome-sm/.claude/settings.json"
# golden_run <old|new> <dialect>: writes $T/golden-<dialect>-<which> and its .rc
golden_run() {
  local which="$1" dialect="$2" groot ghome="$T/ghome"
  local -a denv
  if [ "$which" = old ]; then groot="$T/old"; else groot="$ROOT"; fi
  case "$dialect" in
    claude) denv=(CLAUDE_PLUGIN_ROOT="$groot") ;;
    cursor) denv=(CURSOR_PLUGIN_ROOT="$groot") ;;
    copilot) denv=(COPILOT_CLI=1 CLAUDE_PLUGIN_ROOT="$groot") ;;
    claude-systemMessage) denv=(CLAUDE_PLUGIN_ROOT="$groot"); ghome="$T/ghome-sm" ;;
  esac
  mkdir -p "$T/grt-$dialect-$which"
  (cd "$T/gcwd" && env -i HOME="$ghome" PATH=/usr/bin:/bin XDG_RUNTIME_DIR="$T/grt-$dialect-$which" "${denv[@]}" \
    "$bash_bin" "$groot/hooks/session-start" <"$T/golden-in" >"$T/golden-$dialect-$which" 2>/dev/null)
  echo "$?" >"$T/golden-$dialect-$which.rc"
}
if git -C "$ROOT" show "$GOLDEN_BASE:hooks/session-start" >"$T/old/hooks/session-start" 2>"$T/golden-git-err"; then
  for dialect in claude cursor copilot claude-systemMessage; do
    golden_run old "$dialect"; golden_run new "$dialect"
    g="$T/golden-$dialect"
    exercised=0
    if [ "$dialect" = claude-systemMessage ] && ! grep -q '"systemMessage"' "$g-new"; then exercised=1; fi
    if [ "$(cat "$g-old.rc")" = 0 ] && [ "$(cat "$g-new.rc")" = 0 ] && [ "$exercised" = 0 ] \
       && [ -s "$g-new" ] && cmp -s "$g-old" "$g-new"; then
      report "golden $dialect (normal PATH unchanged since $GOLDEN_BASE)" 0 ""
    else
      report "golden $dialect (normal PATH unchanged since $GOLDEN_BASE)" 1 "rc old=$(cat "$g-old.rc") new=$(cat "$g-new.rc") systemMessage-missing=$exercised; $(cmp "$g-old" "$g-new" 2>&1)"
    fi
  done
else
  echo "SKIP: golden (git show $GOLDEN_BASE failed, e.g. a shallow or tarball checkout: $(head -c 200 "$T/golden-git-err"))"
fi

exit $fail
