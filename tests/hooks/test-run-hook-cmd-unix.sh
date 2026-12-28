#!/usr/bin/env bash
# Asserts hooks/run-hook.cmd (the polyglot launcher) dispatches on Unix with an
# empty PATH, propagates exit codes, never execs a bash planted in the working
# directory, never re-execs itself, and that its Windows cmd half still matches the
# pinned upstream v7.1.0 bytes. The Unix half, hooks/run-hook-unix.sh, is ours.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PINNED_CMD_HALF=df20fb08576516d4b49daecba947879766cd8b120a5c8583e4209933cb77ac4b
fail=0
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
bash_bin="$(command -v bash)"
# busybox ash and mksh, when present, run the launcher the way /bin/dash does:
# none of them sets $BASH. An Alpine container has both
# (tests/shells/run-in-container.sh); elsewhere their rows SKIP visibly.
ash_bin=""
if bb=$(command -v busybox); then
  mkdir -p "$TMP/shells"
  ln -s "$bb" "$TMP/shells/ash" # busybox runs the applet its argv0 names
  ash_bin="$TMP/shells/ash"
  [ -x "$ash_bin" ] || { ash_bin=""; echo "SKIP: every busybox ash row (ash symlink not usable)"; }
else
  echo "SKIP: every busybox ash row (busybox not found)"
fi
mksh_bin=$(command -v mksh) || { mksh_bin=""; echo "SKIP: every mksh row (mksh not found)"; }

root="$TMP/plugin"
mkdir -p "$root/hooks"
cp -f "$ROOT/hooks/run-hook.cmd" "$ROOT/hooks/run-hook-unix.sh" "$root/hooks/"
printf '#!/bin/sh\necho probe-ran\n' > "$root/hooks/probe-ok"
printf '#!/bin/sh\necho probe-ran\nexit 7\n' > "$root/hooks/probe-exit"
chmod +x "$root/hooks/run-hook.cmd" "$root/hooks/probe-ok" "$root/hooks/probe-exit"

report() { # desc | ok(0/1) | detail
  if [ "$2" = 0 ]; then echo "PASS: $1"; else echo "FAIL: $1"; echo "  $3"; fail=1; fi
}

# The cmd half is every byte from the "@echo off" line to the end. Each line above
# it must start with a colon, or cmd would run it.
cmd_half_sha='
import hashlib, sys
top, found, half = open(sys.argv[1], "rb").read().partition(b"@echo off\n")
if not found:
    sys.exit("no @echo off line")
if not all(line.startswith(b":;") for line in top.splitlines()):
    sys.exit("a line above @echo off is not a cmd label")
print(hashlib.sha256(found + half).hexdigest())
'
if command -v python3 >/dev/null 2>&1; then
  actual=$(python3 -I -c "$cmd_half_sha" "$ROOT/hooks/run-hook.cmd" 2>&1)
  if [ "$actual" = "$PINNED_CMD_HALF" ]; then report "cmd-half sha256 pin (upstream v7.1.0)" 0 ""; else report "cmd-half sha256 pin (upstream v7.1.0)" 1 "got $actual"; fi
else
  report "cmd-half sha256 pin (python3 not found)" 1 "python3 is required to compute the sha256"
fi

out=$(env -i HOME="$TMP" PATH= "$bash_bin" "$root/hooks/run-hook.cmd" probe-ok 2>&1); rc=$?
if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "empty PATH dispatches" 0 ""; else report "empty PATH dispatches" 1 "rc=$rc out=$out"; fi

out=$(env -i HOME="$TMP" PATH= "$bash_bin" "$root/hooks/run-hook.cmd" probe-exit 2>&1); rc=$?
if [ "$rc" = 7 ] && [[ "$out" == *probe-ran* ]]; then report "exit code propagates under empty PATH" 0 ""; else report "exit code propagates under empty PATH" 1 "rc=$rc out=$out"; fi

# shellcheck disable=SC2016 # $1/$2 are expanded by the inner bash, not this shell
out=$("$bash_bin" -c 'cd "$1" && exec "$2" run-hook.cmd probe-ok' _ "$root/hooks" "$bash_bin" 2>&1); rc=$?
if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "bare name from hooks/" 0 ""; else report "bare name from hooks/" 1 "rc=$rc out=$out"; fi

ln -s "$root/hooks/run-hook.cmd" "$root/hooks\\run-hook.cmd"
out=$(cd "$root" && "$bash_bin" 'hooks\run-hook.cmd' probe-ok 2>&1); rc=$?
if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "backslash in \$0" 0 ""; else report "backslash in \$0" 1 "rc=$rc out=$out"; fi

# --- a bash planted in the working directory never runs (security) ---
# An empty or relative PATH entry makes a lookup search the cwd, which for a
# hook is an untrusted project. The cwd is reached through a symlink so the
# logical and physical paths differ.
mkdir -p "$TMP/evil"
ln -s "$TMP/evil" "$TMP/evlink"
for b in bash sh; do
  printf '#!/bin/sh\n: > "%s/ran-%s"\n' "$TMP" "$b" >"$TMP/evil/$b"
  chmod +x "$TMP/evil/$b"
done
L="$root/hooks/run-hook.cmd"
planted_ran() { # prints the planted names that ran, and clears the markers
  local m ran=""
  for m in "$TMP"/ran-*; do [ -e "$m" ] && ran="$ran ${m##*/ran-}"; done
  rm -f "$TMP"/ran-*
  printf '%s' "$ran"
}
# run_evil <PATH value> <command...>: from the planted cwd; sets rc, out, ran.
run_evil() {
  local p="$1"; shift
  out=$(cd "$TMP/evlink" && env -i HOME="$TMP" PWD="$TMP/evlink" PATH="$p" "$@" </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
}
# want_probe <PATH value>: "yes" when an absolute entry of it holds a bash (the
# launcher then runs the probe), "no" when none does (it must exit 0 silently;
# e.g. macOS has no /usr/bin/bash, Linux with a merged /usr does).
want_probe() {
  local e
  local IFS=:
  for e in $1; do
    case "$e" in /*) if [ -x "$e/bash" ]; then echo yes; return; fi ;; esac
  done
  echo no
}
planted_check() { # name | want-probe(yes/no)
  local probe_ok=0
  if [ "$2" = yes ]; then
    if [[ "$out" != *probe-ran* ]]; then probe_ok=1; fi
  else
    if [[ "$out" == *probe-ran* ]]; then probe_ok=1; fi
  fi
  if [ "$rc" = 0 ] && [ -z "$ran" ] && [ "$probe_ok" = 0 ]; then report "$1 (probe runs: $2)" 0 ""; else report "$1 (probe runs: $2)" 1 "rc=$rc planted ran:[$ran] out=$out"; fi
}

for sh_bin in /bin/dash "$ash_bin" "$mksh_bin"; do
  if [ -z "$sh_bin" ]; then continue; fi
  if [ -x "$sh_bin" ]; then
    for p in "" ".:/usr/bin" ":/usr/bin"; do
      run_evil "$p" "$sh_bin" "$L" probe-ok
      planted_check "planted bash: $sh_bin launcher, PATH='$p'" "$(want_probe "${p:-/usr/bin:/bin}")"
    done
  else
    echo "SKIP: planted bash under /bin/dash (/bin/dash not found)"
  fi
done

# bash started with argv0 "bash" fills $BASH by a PATH search, which can land
# in the cwd. exec -a works on bash 3.2 and 5.x.
for p in "" ".:/usr/bin"; do
  # shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
  run_evil "$p" "$bash_bin" -c 'exec -a bash "$0" "$@"' "$bash_bin" "$L" probe-ok
  planted_check "planted bash: argv0 bash, PATH='$p'" "$(want_probe "${p:-/usr/bin:/bin}")"
done
# No bash on the cleaned PATH, so the $BASH fallback is reached, and $BASH is
# the planted cwd bash: it must be refused (exit 0, nothing runs).
# shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
run_evil "/nonexistent:" "$bash_bin" -c 'exec -a bash "$0" "$@"' "$bash_bin" "$L" probe-ok
planted_check "planted bash: argv0 bash, PATH='/nonexistent:' (\$BASH in cwd refused)" no
# $BASH = <cwd>/lnk/../../bash, with lnk -> a/b/c inside the project. Read
# textually, that is the directory above the cwd; exec resolves the symlink
# before the "..", so it runs <cwd>/a/bash. The check must agree with exec.
mkdir -p "$TMP/evil/a/b/c"
ln -s a/b/c "$TMP/evil/lnk"
printf '#!/bin/sh\n: > "%s/ran-dotdot"\n' "$TMP" >"$TMP/evil/a/bash"
chmod +x "$TMP/evil/a/bash"
# shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
run_evil "/nonexistent:lnk/../.." "$bash_bin" -c 'exec -a bash "$0" "$@"' "$bash_bin" "$L" probe-ok
if [ "$rc" = 0 ] && [ -z "$ran" ] && [ -z "$out" ]; then report "planted bash: \$BASH reaches the cwd through a symlink and .. (refused, silent exit)" 0 ""; else report "planted bash: \$BASH reaches the cwd through a symlink and .. (refused, silent exit)" 1 "rc=$rc planted ran:[$ran] out=$out"; fi
# The PATH clean-up is what stops this one: in POSIX mode bash's `command -v`
# turns an empty entry's hit into an absolute cwd path, which rule (a) would
# accept. The real bash sits on an absolute entry after it.
mkdir -p "$TMP/realbin"
ln -s "$bash_bin" "$TMP/realbin/bash"
run_evil ":$TMP/realbin" "$bash_bin" --posix "$L" probe-ok
planted_check "planted bash: bash --posix launcher, PATH=':<dir with a real bash>'" yes
# ...while a $BASH outside the cwd is still used when PATH has no bash.
run_evil "/nonexistent" "$bash_bin" "$L" probe-ok
planted_check "bash-less PATH falls back to an absolute \$BASH" yes

# --- containment covers the project root, not just the cwd tree ---
# A hook can run from a subdirectory of the project, and $BASH = <root>/bash
# is outside the cwd tree but inside the project. The project root is
# CLAUDE_PROJECT_DIR, else CURSOR_PROJECT_DIR, when absolute. bash gets that
# $BASH from an absolute argv0, so no . or .. component or cwd prefix
# refuses it first and the root check is what decides.
mkdir -p "$TMP/proj/sub"
printf '#!/bin/sh\n: > "%s/ran-rootbash"\n' "$TMP" >"$TMP/proj/bash"
chmod +x "$TMP/proj/bash"
for pv in CLAUDE_PROJECT_DIR CURSOR_PROJECT_DIR; do
  # shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
  out=$(cd "$TMP/proj/sub" && env -i HOME="$TMP" PWD="$TMP/proj/sub" PATH=/nonexistent "$pv=$TMP/proj" \
    "$bash_bin" -c 'exec -a "$0" "$@"' "$TMP/proj/bash" "$bash_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
  if [ "$rc" = 0 ] && [ -z "$ran" ] && [ -z "$out" ]; then report "\$BASH inside $pv from a subdirectory cwd (refused, silent exit)" 0 ""; else report "\$BASH inside $pv from a subdirectory cwd (refused, silent exit)" 1 "rc=$rc planted ran:[$ran] out=$out"; fi
done
# A project root elsewhere still lets an outside $BASH through; a named root
# that does not resolve refuses it (fail closed).
out=$(cd "$TMP/evil" && env -i HOME="$TMP" PATH=/nonexistent CLAUDE_PROJECT_DIR="$TMP/proj" "$bash_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "\$BASH outside CLAUDE_PROJECT_DIR is used" 0 ""; else report "\$BASH outside CLAUDE_PROJECT_DIR is used" 1 "rc=$rc out=$out"; fi
out=$(cd "$TMP/evil" && env -i HOME="$TMP" PATH=/nonexistent CLAUDE_PROJECT_DIR="$TMP/no-such-root" "$bash_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
if [ "$rc" = 0 ] && [ -z "$out" ]; then report "unresolvable CLAUDE_PROJECT_DIR refuses \$BASH" 0 ""; else report "unresolvable CLAUDE_PROJECT_DIR refuses \$BASH" 1 "rc=$rc out=$out"; fi

# --- cwd / contains every $BASH (bash 5.3 pattern quirk) ---
# The containment pattern strips the cwd's trailing /; at cwd / that leaves
# an empty prefix, and bash 5.3 does not match "${v%/}"/* when the expansion
# is empty (dash and bash 3.2 do). With no bash on PATH, an absolute $BASH must
# still be refused there. Run under every shell we can find.
seen=" "
for sh_bin in /opt/homebrew/bin/bash /usr/local/bin/bash /bin/bash /bin/dash "$bash_bin" "$ash_bin" "$mksh_bin"; do
  if [ ! -x "$sh_bin" ]; then continue; fi
  case "$seen" in *" $sh_bin "*) continue ;; esac
  seen="$seen$sh_bin "
  out=$(cd / && env -i HOME="$TMP" PWD=/ PATH=/nonexistent BASH="$bash_bin" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  if [ "$rc" = 0 ] && [ -z "$out" ]; then report "cwd / refuses \$BASH ($sh_bin)" 0 ""; else report "cwd / refuses \$BASH ($sh_bin)" 1 "rc=$rc out=$out"; fi
  # With a project root elsewhere. The cwd-prefix rule now refuses both of
  # these first; the R1 outside-symlink row pins the final check's cwd half.
  out=$(cd / && env -i HOME="$TMP" PWD=/ PATH=/nonexistent BASH="$bash_bin" CLAUDE_PROJECT_DIR="$TMP/proj" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  if [ "$rc" = 0 ] && [ -z "$out" ]; then report "cwd /, CLAUDE_PROJECT_DIR elsewhere, refuses \$BASH ($sh_bin)" 0 ""; else report "cwd /, CLAUDE_PROJECT_DIR elsewhere, refuses \$BASH ($sh_bin)" 1 "rc=$rc out=$out"; fi
done

# --- containment shapes under dash, busybox ash, mksh, bash 3.2 and bash 5.x ---
# No bash on the cleaned PATH, so the $BASH fallback decides. The planted
# $BASH is spelled absolutely, with no . or .. component and no cwd prefix,
# so the root, // and .git logic is what refuses it. (An absolute PATH entry
# cannot deliver it: the cleaned PATH keeps that entry, and `command -v`
# would pick the bash there directly.) Under bash, $BASH is the absolute
# argv0; under dash, which leaves $BASH alone, it is set to the same string.
# cont_run <shell> <cwd> <$BASH> [VAR=value...]: sets rc, out, ran.
cont_run() {
  local sh_bin="$1" dir="$2" bv="$3"; shift 3
  # shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
  case "$sh_bin" in
    */dash|*/ash|*/mksh) out=$(cd "$dir" && env -i HOME="$TMP" PATH=/nonexistent BASH="$bv" "$@" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
    *) out=$(cd "$dir" && env -i HOME="$TMP" PATH=/nonexistent "$@" "$bash_bin" -c 'exec -a "$0" "$@"' "$bv" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
  esac
  ran=$(planted_ran)
}
cont_refused() { # name
  if [ "$rc" = 0 ] && [ -z "$ran" ] && [ -z "$out" ]; then report "$1 (refused, silent exit)" 0 ""; else report "$1 (refused, silent exit)" 1 "rc=$rc planted ran:[$ran] out=$out"; fi
}
for t in cp gp gf gn; do
  mkdir -p "$TMP/$t/proj/sub"
  printf '#!/bin/sh\n: > "%s/ran-contbash"\n' "$TMP" >"$TMP/$t/proj/bash"
  chmod +x "$TMP/$t/proj/bash"
done
mkdir -p "$TMP/gp/proj/.git"
printf 'gitdir: /elsewhere\n' >"$TMP/gf/proj/.git"
# gn: a nested .git the project itself can plant (or a submodule) must not
# shrink the root to the subdirectory.
mkdir -p "$TMP/gn/proj/.git"
printf 'gitdir: /elsewhere\n' >"$TMP/gn/proj/sub/.git"
C="$TMP/cp/proj"
seen=" "
for sh_bin in /bin/dash /bin/bash /opt/homebrew/bin/bash "$bash_bin" "$ash_bin" "$mksh_bin"; do
  if [ ! -x "$sh_bin" ]; then continue; fi
  case "$seen" in *" $sh_bin "*) continue ;; esac
  seen="$seen$sh_bin "
  # A leading // survives cd -P and pwd -P in bash (dash collapses it).
  cont_run "$sh_bin" "$C/sub" "$C/bash" CLAUDE_PROJECT_DIR=/
  cont_refused "CLAUDE_PROJECT_DIR=/ contains \$BASH ($sh_bin)"
  cont_run "$sh_bin" "$C/sub" "$C/bash" CLAUDE_PROJECT_DIR="/$C"
  cont_refused "CLAUDE_PROJECT_DIR=//<proj> contains \$BASH ($sh_bin)"
  cont_run "$sh_bin" "$C/sub" "/$C/bash" PWD="/$C/sub" CLAUDE_PROJECT_DIR="$C"
  cont_refused "inherited PWD=//<proj>/sub, \$BASH=//<proj>/bash ($sh_bin)"
  # Control: an outside bash still runs under a //-spelled root.
  out=$(cd "$C/sub" && env -i HOME="$TMP" PATH=/nonexistent BASH="$bash_bin" CLAUDE_PROJECT_DIR="/$C" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "outside \$BASH runs under CLAUDE_PROJECT_DIR=//<proj> ($sh_bin)" 0 ""; else report "outside \$BASH runs under CLAUDE_PROJECT_DIR=//<proj> ($sh_bin)" 1 "rc=$rc out=$out"; fi
  # A relative root variable fails closed, even for an outside bash.
  for pv in CLAUDE_PROJECT_DIR CURSOR_PROJECT_DIR; do
    cont_run "$sh_bin" "$C/sub" "$C/bash" "$pv=proj"
    cont_refused "relative $pv refuses \$BASH ($sh_bin)"
    out=$(cd "$C/sub" && env -i HOME="$TMP" PATH=/nonexistent BASH="$bash_bin" "$pv=proj" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
    ran=$(planted_ran)
    cont_refused "relative $pv refuses an outside \$BASH ($sh_bin)"
  done
  # No root variable: the nearest ancestor holding .git is a root too.
  for t in gp gf gn; do
    cont_run "$sh_bin" "$TMP/$t/proj/sub" "$TMP/$t/proj/bash"
    cont_refused "no root variable, \$BASH inside the .git ancestor ($t) ($sh_bin)"
  done
  out=$(cd "$TMP/gp/proj/sub" && env -i HOME="$TMP" PATH=/nonexistent BASH="$bash_bin" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "outside \$BASH runs below a .git ancestor ($sh_bin)" 0 ""; else report "outside \$BASH runs below a .git ancestor ($sh_bin)" 1 "rc=$rc out=$out"; fi
done

# --- a relative PATH entry with no root variable and no .git (R1) ---
# The root is then just the cwd, and a relative entry reaches a bash above or
# beside it: through ".." (<cwd>/../bash, <cwd>/../other/bash), or through a
# symlink the project ships (nm -> ../evilnm, entry nm/.bin). bash builds
# $BASH as $PWD/<entry>/bash (bash 5.x: from its canonical cwd), so a $BASH
# with a . or .. component, or one that literally starts with the logical cwd
# (as given or canonical) or the physical cwd, is refused.
mkdir -p "$TMP/ng/proj/sub" "$TMP/ng/proj/other" "$TMP/ng/proj/evilnm/.bin"
ln -s ../evilnm "$TMP/ng/proj/sub/nm"
ln -s ng/proj "$TMP/ngl"
for b in "$TMP/ng/proj/bash" "$TMP/ng/proj/other/bash" "$TMP/ng/proj/evilnm/.bin/bash"; do
  printf '#!/bin/sh\n: > "%s/ran-relbash"\necho PLANTED\n' "$TMP" >"$b"
  chmod +x "$b"
done
NG="$TMP/ng/proj/sub"
NGL="$TMP/ngl/sub"
NGP=$(cd -P "$NG" && pwd -P)
mkdir -p "$TMP/ct/cwd" "$TMP/ct/elsewhere"
ln -s cwd "$TMP/ct/alias"
printf '#!/bin/sh\n: > "%s/ran-ctbash"\necho PLANTED\n' "$TMP" >"$TMP/ct/cwd/bash"
chmod +x "$TMP/ct/cwd/bash"
# rel_run <shell> <PATH entry>: from $NG; bash looks itself up through the
# entry, dash gets $BASH and $PWD as that bash would have them. Sets rc, out,
# ran.
rel_run() {
  local sh_bin="$1" e="$2"
  # shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
  case "$sh_bin" in
    */dash|*/ash|*/mksh) out=$(cd "$NG" && env -i HOME="$TMP" PWD="$NG" PATH=/nonexistent BASH="$NG/$e/bash" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
    *) out=$(cd "$NG" && env -i HOME="$TMP" PATH="/nonexistent:$e" "$bash_bin" -c 'exec -a bash "$0" "$@"' "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
  esac
  ran=$(planted_ran)
}
# dash_bash <shell> <$BASH value> [PWD value, default $NG]: runs the launcher
# under that shell (dash, ash or mksh: none sets $BASH) from $NG with them.
dash_bash() {
  out=$(cd "$NG" && env -i HOME="$TMP" PWD="${3:-$NG}" PATH=/nonexistent BASH="$2" "$1" "$L" probe-ok </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
}
seen=" "
for sh_bin in /bin/dash /bin/bash /opt/homebrew/bin/bash "$bash_bin" "$ash_bin" "$mksh_bin"; do
  if [ ! -x "$sh_bin" ]; then continue; fi
  case "$seen" in *" $sh_bin "*) continue ;; esac
  seen="$seen$sh_bin "
  # bash drops a leading ./ from an entry (./nm/.bin gives <cwd>/nm/.bin/bash)
  # but keeps an inner one: nm/./.bin and nm/.bin/. give <cwd>/nm/./.bin/bash
  # and <cwd>/nm/.bin/./bash. When the launcher or shim runs as its own
  # process (as the harness runs it, or via bash <file> / sh <file>), such a
  # lookup starts with a spelling of the cwd it compares against, so the
  # prefix rule refuses it as well as the . rule. The exception is a file
  # sourced (. <file>) after a cd: $BASH keeps the old cwd, only the . rule
  # refuses nm/./.bin, and plain nm/.bin runs a planted bash. Sourcing is
  # unsupported and not tested here.
  for e in .. ../other nm/.bin ./nm/.bin nm/./.bin nm/.bin/.; do
    rel_run "$sh_bin" "$e"
    cont_refused "no root, no .git, PATH entry '$e' reaches a planted bash ($sh_bin)"
  done
  # An inherited $PWD spelled non-canonically, from the symlinked cwd: bash
  # 5.x builds $BASH from its canonical cwd but keeps $PWD as given, so
  # neither the literal $PWD prefix nor the physical one matches. Under dash
  # an exported $BASH can carry the canonical spelling the same way.
  for pw in "$TMP//ngl/sub" "$TMP/./ngl/sub" "$NGL//" "$TMP/ngl//sub/"; do
    # shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
    case "$sh_bin" in
      */dash|*/ash|*/mksh) out=$(cd "$NGL" && env -i HOME="$TMP" PWD="$pw" PATH=/nonexistent BASH="$NGL/nm/.bin/bash" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
      *) out=$(cd "$NGL" && env -i HOME="$TMP" PWD="$pw" PATH=/nonexistent:nm/.bin "$bash_bin" -c 'exec -a bash "$0" "$@"' "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
    esac
    ran=$(planted_ran)
    cont_refused "no root, no .git, entry nm/.bin, inherited PWD=${pw#"$TMP"} ($sh_bin)"
  done
  # A mid-path /../ with no cwd prefix: only the . and .. rule refuses it.
  cont_run "$sh_bin" "$NG" "$TMP/ng/proj/other/../bash"
  cont_refused "no root, no .git, \$BASH=<proj>/other/../bash outside the cwd ($sh_bin)"
  # The same for a /./ and a trailing /. component: bash keeps an absolute
  # argv0 verbatim as $BASH, so only the . rule refuses these. They use an
  # absolute argv0 because, for an executed launcher or shim, no lookup
  # spelling is refused by the . rule alone (see the entry loop).
  cont_run "$sh_bin" "$NG" "$TMP/ng/proj/./bash"
  cont_refused "no root, no .git, \$BASH=<proj>/./bash outside the cwd ($sh_bin)"
  cont_run "$sh_bin" "$NG" "$TMP/ng/proj/other/."
  cont_refused "no root, no .git, \$BASH=<proj>/other/. outside the cwd ($sh_bin)"
  # $BASH reached through a symlink outside the cwd that points into it, with
  # the root elsewhere: only the cwd half of the final check refuses it.
  cont_run "$sh_bin" "$TMP/ct/cwd" "$TMP/ct/alias/bash" CLAUDE_PROJECT_DIR="$TMP/ct/elsewhere"
  cont_refused "\$BASH in the cwd through an outside symlink, root elsewhere ($sh_bin)"
  # The same symlinked entry from a symlinked (logical) cwd, $PWD inherited.
  # shellcheck disable=SC2016 # $0/$@ are expanded by the inner bash
  case "$sh_bin" in
    */dash|*/ash|*/mksh) out=$(cd "$NGL" && env -i HOME="$TMP" PWD="$NGL" PATH=/nonexistent BASH="$NGL/nm/.bin/bash" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
    *) out=$(cd "$NGL" && env -i HOME="$TMP" PWD="$NGL" PATH=/nonexistent:nm/.bin "$bash_bin" -c 'exec -a bash "$0" "$@"' "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$? ;;
  esac
  ran=$(planted_ran)
  cont_refused "no root, no .git, entry nm/.bin from a symlinked cwd ($sh_bin)"
  # Controls: a bash outside the project still runs, as $BASH and through
  # an absolute PATH entry.
  out=$(cd "$NG" && env -i HOME="$TMP" PATH=/nonexistent BASH="$bash_bin" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "no root, no .git: outside \$BASH runs ($sh_bin)" 0 ""; else report "no root, no .git: outside \$BASH runs ($sh_bin)" 1 "rc=$rc out=$out"; fi
  out=$(cd "$NG" && env -i HOME="$TMP" PATH="/nonexistent:$TMP/realbin" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "no root, no .git: bash on an absolute PATH entry runs ($sh_bin)" 0 ""; else report "no root, no .git: bash on an absolute PATH entry runs ($sh_bin)" 1 "rc=$rc out=$out"; fi
done
for sh_bin in /bin/dash "$ash_bin" "$mksh_bin"; do
  if [ -z "$sh_bin" ]; then continue; fi
  if [ ! -x "$sh_bin" ]; then
    echo "SKIP: \$BASH . and .. components under /bin/dash (/bin/dash not found)"
    continue
  fi
  sn=${sh_bin##*/}
  # Any . or .. component is refused, wherever it sits.
  dash_bash "$sh_bin" "$TMP/ng/proj/./bash"
  cont_refused "\$BASH with a /./ component ($sn)"
  dash_bash "$sh_bin" "$TMP/ng/proj/other/."
  cont_refused "\$BASH ending in /. ($sn)"
  dash_bash "$sh_bin" "$TMP/ng/proj/other/.."
  cont_refused "\$BASH ending in /.. ($sn)"
  # Each prefix on its own: $PWD is the symlinked spelling, $BASH starts with
  # it (logical) or with the physical cwd. Then a leading // on either side.
  dash_bash "$sh_bin" "$NGL/nm/.bin/bash" "$NGL"
  cont_refused "\$BASH starts with the logical cwd ($sn)"
  dash_bash "$sh_bin" "$NGP/nm/.bin/bash" "$NGL"
  cont_refused "\$BASH starts with the physical cwd ($sn)"
  dash_bash "$sh_bin" "$NGL/nm/.bin/bash" "/$NGL"
  cont_refused "\$BASH starts with the logical cwd, PWD=//... ($sn)"
  dash_bash "$sh_bin" "/$NGL/nm/.bin/bash" "$NGL"
  cont_refused "\$BASH=//<logical cwd>/... ($sn)"
done

# --- an absolute PATH entry inside the project (security review #8) ---
# The cleaned PATH keeps absolute entries, and one can sit inside the project
# (<proj>/node_modules/.bin from npm exec, direnv PATH_add). Each bash on
# the cleaned PATH gets the same containment as $BASH, and the launcher takes
# the first that passes: here the in-project one is refused and the real bash
# further down (/usr/bin:/bin) runs the probe, under every launcher shell.
mkdir -p "$TMP/ab/proj/.git" "$TMP/ab/proj/sub" "$TMP/ab/proj/other" "$TMP/ab/nogit/sub" "$TMP/ab/nogit/other"
ln -s proj/sub "$TMP/ab/alias"
for b in "$TMP/ab/proj/sub/bash" "$TMP/ab/nogit/sub/bash"; do
  printf '#!/bin/sh\n: > "%s/ran-absbash"\necho PLANTED\n' "$TMP" >"$b"
  chmod +x "$b"
done
AB="$TMP/ab/proj"
# abs_run <shell> <cwd> <first PATH entry> [VAR=value...]: the entry is
# followed by /usr/bin:/bin. Sets rc, out, ran.
abs_run() {
  local sh_bin="$1" dir="$2" e="$3"; shift 3
  out=$(cd "$dir" && env -i HOME="$TMP" PWD="$dir" PATH="$e:/usr/bin:/bin" "$@" "$sh_bin" "$L" probe-ok </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
}
# abs_check <name> <want-probe yes/no>
abs_check() {
  local probe_ok=0
  if [ "$2" = yes ]; then
    if [[ "$out" != *probe-ran* ]]; then probe_ok=1; fi
  else
    if [ -n "$out" ]; then probe_ok=1; fi
  fi
  if [ "$rc" = 0 ] && [ -z "$ran" ] && [ "$probe_ok" = 0 ]; then report "$1 (probe runs: $2)" 0 ""; else report "$1 (probe runs: $2)" 1 "rc=$rc planted ran:[$ran] out=$out"; fi
}
seen=" "
for sh_bin in /bin/dash /bin/bash /opt/homebrew/bin/bash "$bash_bin" "$ash_bin" "$mksh_bin"; do
  if [ ! -x "$sh_bin" ]; then continue; fi
  case "$seen" in *" $sh_bin "*) continue ;; esac
  seen="$seen$sh_bin "
  want=$(want_probe /usr/bin:/bin)
  # Review probe P4 case i: the entry is inside the cwd tree.
  abs_run "$sh_bin" "$AB" "$AB/sub"
  abs_check "absolute in-project PATH entry, cwd tree ($sh_bin)" "$want"
  # Outside the cwd tree, inside the project root: CLAUDE_PROJECT_DIR, then
  # the highest .git ancestor when no root variable is set.
  abs_run "$sh_bin" "$AB/other" "$AB/sub" CLAUDE_PROJECT_DIR="$AB"
  abs_check "absolute in-project PATH entry, CLAUDE_PROJECT_DIR root ($sh_bin)" "$want"
  abs_run "$sh_bin" "$AB/other" "$AB/sub"
  abs_check "absolute in-project PATH entry, .git ancestor root ($sh_bin)" "$want"
  # Spelled from outside the project through a symlink into it (physical
  # check), and with a .. component (no .git, so the root is the cwd).
  abs_run "$sh_bin" "$AB" "$TMP/ab/alias"
  abs_check "absolute PATH entry symlinked into the project ($sh_bin)" "$want"
  abs_run "$sh_bin" "$TMP/ab/nogit/other" "$TMP/ab/nogit/other/../sub"
  abs_check "absolute PATH entry with a .. component ($sh_bin)" "$want"
  case "$sh_bin" in
    */dash|*/ash|*/mksh)
      # An inherited outside $BASH is the fallback, so the hook still runs.
      abs_run "$sh_bin" "$AB" "$AB/sub" BASH="$bash_bin"
      abs_check "absolute in-project PATH entry, inherited outside \$BASH ($sh_bin)" yes ;;
  esac
done

# --- the first contained bash on PATH is the one used ---
# first_bash <PATH value>: the first <entry>/bash that is an executable file.
first_bash() {
  local e
  local IFS=:
  for e in $1; do
    if [ -f "$e/bash" ] && [ -x "$e/bash" ]; then echo "$e/bash"; return; fi
  done
}
REAL=$(first_bash /usr/bin:/bin)
# shellcheck disable=SC2016 # $BASH is expanded by the probe
printf '#!/bin/sh\necho "probe-ran BASH=$BASH"\n' >"$root/hooks/probe-which"
chmod +x "$root/hooks/probe-which"
# which_check <name> <want: a bash path, or "none" for a silent exit 0>
which_check() {
  local want_out="probe-ran BASH=$2"
  if [ "$2" = none ]; then want_out=""; fi
  if [ "$rc" = 0 ] && [ -z "$ran" ] && [ "$out" = "$want_out" ]; then report "$1" 0 ""; else report "$1" 1 "rc=$rc planted ran:[$ran] out=[$out] want=[$want_out]"; fi
}
# (a) The harness shape: the registered command is the shebang-less launcher,
# run by a shell's ENOEXEC fallback (sh -c '"$0" ...'), where $BASH is the
# launcher itself or unset. With the in-project bash first on PATH, the real
# bash after it must run the hook.
seen=" "
for sh_bin in /bin/sh /bin/dash /bin/bash /opt/homebrew/bin/bash "$bash_bin" "$ash_bin" "$mksh_bin"; do
  if [ ! -x "$sh_bin" ]; then continue; fi
  case "$seen" in *" $sh_bin "*) continue ;; esac
  seen="$seen$sh_bin "
  # shellcheck disable=SC2016 # $0 is expanded by the inner shell
  out=$(cd "$AB" && env -i HOME="$TMP" PWD="$AB" PATH="$AB/sub:/usr/bin:/bin" "$sh_bin" -c '"$0" probe-which' "$L" </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
  which_check "harness shape ($sh_bin -c), in-project bash first on PATH: real bash runs" "${REAL:-none}"
done
# The same shape end to end, with the real launcher and hook: the bootstrap is
# injected.
hh="$TMP/ab-home"; mkdir -p "$hh/rt"
# shellcheck disable=SC2016 # $0 is expanded by the inner shell
out=$(cd "$AB" && env -i HOME="$hh" XDG_RUNTIME_DIR="$hh/rt" PWD="$AB" CLAUDE_PLUGIN_ROOT="$ROOT" PATH="$AB/sub:/usr/bin:/bin" /bin/sh -c '"$0" session-start' "$ROOT/hooks/run-hook.cmd" </dev/null 2>/dev/null); rc=$?
ran=$(planted_ran)
if [ -n "$REAL" ]; then
  if [ "$rc" = 0 ] && [ -z "$ran" ] && [[ "$out" == *"Production-Grade Doctrine"* ]]; then report "harness shape (/bin/sh -c), real session-start: bootstrap injected" 0 ""; else report "harness shape (/bin/sh -c), real session-start: bootstrap injected" 1 "rc=$rc planted ran:[$ran] out=$(printf '%s' "$out" | head -c 200)"; fi
else
  echo "SKIP: harness shape end to end (no bash in /usr/bin or /bin)"
fi
# (b) The in-project bash is the only bash on PATH: refused, and the launcher
# falls back to $BASH as before: the launcher's bash interpreter runs it,
# dash (no $BASH) exits silently.
seen=" "
for sh_bin in /bin/dash /bin/bash /opt/homebrew/bin/bash "$bash_bin" "$ash_bin" "$mksh_bin"; do
  if [ ! -x "$sh_bin" ]; then continue; fi
  case "$seen" in *" $sh_bin "*) continue ;; esac
  seen="$seen$sh_bin "
  want=$sh_bin
  case "$sh_bin" in */dash|*/ash|*/mksh) want=none ;; esac
  out=$(cd "$AB" && env -i HOME="$TMP" PWD="$AB" PATH="$AB/sub" "$sh_bin" "$L" probe-which </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
  which_check "only bash on PATH is in the project: refused, \$BASH fallback ($sh_bin)" "$want"
done
# (c) A ~/.local/bin bash when HOME is also the project root (the over-refusal
# R1 accepted): refused, and /bin/bash further down PATH runs the hook. As
# CLAUDE_PROJECT_DIR, and as the .git ancestor with no root variable; spelled
# absolutely and as a literal ~ entry. Also HOME as the checkout itself (a
# container or CI image, user decision 2026-10-28): HOME holds the .git, no
# root variable, cwd a subdirectory: a bash planted anywhere under HOME
# (node_modules/.bin, .local/bin) never runs.
FH="$TMP/fakehome"
mkdir -p "$FH/.local/bin" "$FH/work/.git" "$FH/sub" "$FH/node_modules/.bin"
printf '#!/bin/sh\n: > "%s/ran-homebash"\necho PLANTED\n' "$TMP" >"$FH/.local/bin/bash"
printf '#!/bin/sh\n: > "%s/ran-homenmbash"\necho PLANTED\n' "$TMP" >"$FH/node_modules/.bin/bash"
chmod +x "$FH/.local/bin/bash" "$FH/node_modules/.bin/bash"
seen=" "
for sh_bin in /bin/dash /bin/bash /opt/homebrew/bin/bash "$bash_bin" "$ash_bin" "$mksh_bin"; do
  if [ ! -x "$sh_bin" ]; then continue; fi
  case "$seen" in *" $sh_bin "*) continue ;; esac
  seen="$seen$sh_bin "
  # shellcheck disable=SC2088 # a literal ~ entry, mapped to $HOME by the launcher
  for e in "$FH/.local/bin" "~/.local/bin"; do
    out=$(cd "$FH/work" && env -i HOME="$FH" PWD="$FH/work" CLAUDE_PROJECT_DIR="$FH" PATH="$e:/usr/bin:/bin" "$sh_bin" "$L" probe-which </dev/null 2>&1); rc=$?
    ran=$(planted_ran)
    which_check "HOME is CLAUDE_PROJECT_DIR, PATH entry $e: /usr/bin:/bin bash runs ($sh_bin)" "${REAL:-none}"
  done
  mkdir -p "$FH/.git"
  out=$(cd "$FH/work" && env -i HOME="$FH" PWD="$FH/work" PATH="$FH/.local/bin:/usr/bin:/bin" "$sh_bin" "$L" probe-which </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
  which_check "HOME is the .git-ancestor root: /usr/bin:/bin bash runs ($sh_bin)" "${REAL:-none}"
  # shellcheck disable=SC2088 # a literal ~ entry, mapped to $HOME by the launcher
  for e in "$FH/node_modules/.bin" "$FH/.local/bin" "~/.local/bin"; do
    out=$(cd "$FH/sub" && env -i HOME="$FH" PWD="$FH/sub" PATH="$e:/usr/bin:/bin" "$sh_bin" "$L" probe-which </dev/null 2>&1); rc=$?
    ran=$(planted_ran)
    which_check "HOME is the checkout, no root variable, cwd a subdirectory, PATH entry $e: /usr/bin:/bin bash runs ($sh_bin)" "${REAL:-none}"
  done
  rm -rf "$FH/.git"
  # shellcheck disable=SC2016 # $0 is expanded by the inner shell
  out=$(cd "$FH/work" && env -i HOME="$FH" PWD="$FH/work" CLAUDE_PROJECT_DIR="$FH" PATH="$FH/.local/bin:/usr/bin:/bin" "$sh_bin" -c '"$0" probe-which' "$L" </dev/null 2>&1); rc=$?
  ran=$(planted_ran)
  which_check "HOME is CLAUDE_PROJECT_DIR, harness shape ($sh_bin -c): /usr/bin:/bin bash runs" "${REAL:-none}"
done

# --- no self re-exec (M2): an ENOEXEC fallback sets $BASH to the launcher ---
# bounded <outfile> <command...>: runs it in the background and kills it after
# 10 s (macOS has no timeout(1)); sets rc (124 on timeout).
bounded() {
  local o="$1" pid i=0; shift
  "$@" >"$o" 2>&1 </dev/null &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$i" -ge 100 ]; then
      kill -9 "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; rc=124; return
    fi
    sleep 0.1; i=$((i + 1))
  done
  wait "$pid"; rc=$?
}
# shellcheck disable=SC2016 # $0 is expanded by the inner sh
bounded "$TMP/m2-out" env -i HOME="$TMP" PATH=/usr/bin:/bin /bin/sh -c '"$0" probe-ok' "$L"
out=$(cat "$TMP/m2-out")
if [ "$rc" = 0 ] && [[ "$out" == *probe-ran* ]]; then report "no self re-exec: sh -c '\"\$0\" probe-ok' <launcher>" 0 ""; else report "no self re-exec: sh -c '\"\$0\" probe-ok' <launcher>" 1 "rc=$rc (124 = still running after 10 s) out=$(head -c 300 "$TMP/m2-out")"; fi
# shellcheck disable=SC2016 # $0 is expanded by the inner sh
bounded "$TMP/m2b-out" env -i HOME="$TMP" PATH=/nonexistent /bin/sh -c '"$0" probe-ok' "$L"
if [ "$rc" = 0 ] && [ ! -s "$TMP/m2b-out" ]; then report "no self re-exec, bash-less PATH: exits 0 silently" 0 ""; else report "no self re-exec, bash-less PATH: exits 0 silently" 1 "rc=$rc (124 = still running after 10 s) out=$(head -c 300 "$TMP/m2b-out")"; fi

exit $fail
