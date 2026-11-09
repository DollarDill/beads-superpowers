#!/usr/bin/env bash
# Guard: skills/ and hooks/ must never contain examples that print a secret's
# value. Presence-only idioms (${NAME:-}, grep -q) are allowed.
# Usage: check-secret-echo.sh [ROOT]   (default ROOT: this script's repo root)
# A ROOT inside a git work tree scans `git ls-files skills hooks`; otherwise
# (e.g. the selftest fixture) it scans skills/ and hooks/ by find.
#
# Threat model: this guard catches plain and accidental secret-printing forms, including the
# committed reviewer probe sets (tests/skills/secret-echo-data/). Deliberately obfuscated
# commands and exfiltration through other tools are out of scope for a static line check;
# code review and the dedicated security review own those.
#
# Accepted limits of a static, line-based check (maintainer decision 2026-10-30). Still
# NOT caught: editors/pagers opening hosts.yml (vim, view, nano, open); relative reads such
# as `cd ~/.config/gh && cat hosts.yml`; commands assembled in variables or eval;
# continuation by a trailing `|` or `&&` (only backslash continuation is joined); a
# hosts.yml/config-dir reader not in the reader lists (python, node, perl, install, ...);
# the `hosts.yaml` spelling; recursive credential hunts only when the pattern lacks
# oauth/token or the root is not ~, ~/.config, $HOME or $XDG_CONFIG_HOME; a `find` whose reader
# sits behind another launcher than sudo/doas/env/nice/nohup/timeout/stdbuf/time/command/sh -c;
# and an `echo`/`printf` of a secret whose name matches no CLASS word. env-dump also does NOT
# catch: an inline code span broken across lines (spans never cross lines); a dump in a later
# pipe stage (`x | env | cut`: only each command's first stage is judged); a dump behind another
# launcher (`timeout 5 env`, `xargs env`, `bash -c env`, `ssh host env`, `eval env`) or a wrapper
# option value not in the VAL table; `env "$@"` (unknown words read as a command); other dumpers
# (readonly -p, local, alias, /proc/self/environ; compgen -v/-e print names only); a span
# with an escaped `\|` read as a pipe even outside a table; sudo/nice options in other forms
# (`sudo -Eu me`, `sudo -iu me`, `sudo --user=me`, `nice --adjustment 5`); an env option cluster
# ending in a value-taking letter (`env -0u FOO`); env launching env (`env -C dist env | cut`);
# compact JSON with no space after the colon (`{"command":"env | cut"}`); prompt prefixes other
# than `$ ` (`% `, `user@host:~$ `, `# `); and, in fixture (non-git) mode, unreadable files and
# symlinks, which are skipped. A grouped dump is judged as its own command, so
# `( env ) | grep -q X` and `{ env; } | grep -q X` flag although the pipe is presence-only.
# Any grep or awk error (rc 2+) FAILs the guard rather than reading as clean; grep reads with
# -a, so a NUL byte cannot turn a file into an unscanned "binary file".
# Caught: globs under a prefixed gh config dir (`~/.config/gh/*.yml`, `~/.config/gh/hosts.*`,
# `$GH_CONFIG_DIR/h*`; a bare relative `gh/hosts.*` is not); heredoc
# bodies, fenced code lines and JSON/YAML command strings (all scanned like any other line);
# env dumps inside inline Markdown code spans (single-line spans only).
# echo-secret: a `#` never stops the scan (quotes are deleted before matching, so `echo '#' "$X"`
# and a trailing comment look the same), so an echo/printf line that names a secret variable
# flags even if the name only appears in a trailing comment.
# Quoted spans, $(...), $((...)) and backtick spans count as ONE argument token (simple scan: one
# quote kind and a paren depth, not full shell nesting; deeper nesting may split).
# Prose: reader names that are ordinary English words (less more head tail sort cut paste
# fold column diff pr) flag only when followed by option/redirect/path-like arguments and then
# the path, so "the head of ~/.config/gh/hosts.yml" is clean; every other reader name flags
# anywhere before the path, so prose using one of those as a word there (e.g. "the cat of
# gh/hosts.yml") flags. Quotes are deleted before matching, as the shell would.
# Prose, env-dump: an inline code span holding only a bare dump command used as a word (`env`,
# `set`, `export`, `export -p`, `declare`, `typeset`) is flagged by design, as is the same word
# in prose at a line start, after a `KEY: `/list/prompt prefix ("Note: env"), after ; && || & )
# or $(, or after a ( that opens the command: the guard cannot tell a mention from an instruction
# to run it. Rephrase without the span ("the env command", "bash's set builtin") or name the safe
# form (`env | grep -q NAME`). A ( after a word ("the environment (env) of") is not a boundary, so
# that prose is clean; so are `env -i` (empty environment) and a dump word with arguments ("Note:
# set the flag").
set -uo pipefail

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT" || { echo "FAIL: cannot cd to $ROOT"; exit 1; }

if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  list="$(git ls-files skills hooks)" || { echo "FAIL: git ls-files failed under $ROOT"; exit 1; }
else
  list="$(find skills hooks -type f 2>/dev/null)"
fi
files=()
while IFS= read -r f; do [ -f "$f" ] && files+=("$f"); done <<< "$list"
[ "${#files[@]}" -gt 0 ] || { echo "FAIL: no files scanned under $ROOT"; exit 1; }

CLASS='[A-Z_]*(TOKEN|SECRET|KEY|PASS|CRED|IDENTITY)[A-Z_]*'
fail=0
hit() { echo "SECRET-ECHO: $1:$2: $3"; fail=1; }

# Emit each file as the shell would read it: a physical line ending in an odd number of
# backslashes is joined to the next with NO inserted character (bash deletes backslash-newline,
# even mid-word); simple quotes are dropped so `gh auth "token"` matches like the bare form.
# Swallowed lines become empty so grep -n keeps the first physical line's number. An even
# run (two backslashes) is an escaped backslash: no join.
# `joined FILE 1` (the "span" stream) is for the argument-adjacency rules: quote characters become \002
# (so a quoted word is a non-plain token) and spaces inside a LEAF span - a quote pair, $(...) or
# backtick span with no other span inside it - become \001, making it ONE token. A span that holds
# another span (bash -c '... "x y" ...') stays transparent so the inner span is what gets protected.
# Simple scan (one stack, heuristic nesting), not a shell parser; unbalanced quotes just lose protection,
# and same-kind quotes nested inside a quoted command string (bash -c 'less -p 'a b' ...') still split.
# read -d '' (not $(cat <<...)): bash 3.2 matches quotes/parens inside a heredoc in $( ).
IFS= read -r -d '' JOINED_AWK <<'AWK' || true
function protect(b,   n, k, c, d, i, j, f) {
  n = length(b); d = 0; split("", lf)
  for (k = 1; k <= n; k++) { c = substr(b, k, 1)
    if (c == "\047" || c == "\042" || c == "\140") {
      f = 0; for (i = d; i >= 1; i--) if (ty[i] == c) { f = i; break }
      if (f) { if (!ch[f]) for (j = st[f]; j <= k; j++) lf[j] = 1; d = f - 1 }
      else { d++; ty[d] = c; st[d] = k; ch[d] = 0; if (d > 1) ch[d-1] = 1 }
    } else if (c == "$" && substr(b, k + 1, 1) == "(") {
      d++; ty[d] = "$("; st[d] = k; ch[d] = 0; if (d > 1) ch[d-1] = 1; k++
    } else if (c == "(") { d++; ty[d] = "("; st[d] = k; ch[d] = 1
    } else if (c == ")") {
      f = 0; for (i = d; i >= 1; i--) if (ty[i] == "$(" || ty[i] == "(") { f = i; break }
      if (f) { if (ty[f] == "$(" && !ch[f]) for (j = st[f]; j <= k; j++) lf[j] = 1; d = f - 1 }
    }
  }
}
# One awk run handles every file (own per-file reads, so a continuation never crosses a file
# boundary): ARGV[i] is written to dir/<i-1>.<ext>. Lines with no quote, backtick or paren need
# no span protection, so the span stream skips the per-character scan for them.
BEGIN {
  for (a = 1; a < ARGC; a++) { f = ARGV[a]; out = dir "/" (a - 1) "." ext; printf "" > out
    while ((getline buf < f) > 0) { pad = 0
      while (match(buf, /\\+$/) && RLENGTH % 2 == 1) { sub(/\\$/, "", buf); if ((getline nxt < f) > 0) { buf = buf nxt; pad++ } else break }
      if (q == 0) gsub("[\042\047]", "", buf)
      else if (buf ~ /[\042\047\140(]/) { protect(buf); o = ""; n = length(buf)
        for (k = 1; k <= n; k++) { c = substr(buf, k, 1)
          if (c == "\047" || c == "\042") c = "\002"
          else if ((c == " " || c == "\t") && (k in lf)) c = "\001"
          o = o c }
        buf = o }
      print buf > out; for (i = 0; i < pad; i++) print "" > out }
    close(f); close(out) }
  exit }
AWK

TMPD="$(mktemp -d)" || { echo "FAIL: mktemp"; exit 1; }
trap 'rm -rf "$TMPD"' EXIT
awkfail() { echo "FAIL: awk error ($1)"; exit 1; }  # fail closed: a dead awk must never read as clean
awk -v q=0 -v ext=p -v dir="$TMPD" "$JOINED_AWK" "${files[@]}" || awkfail "plain stream"
awk -v q=1 -v ext=s -v dir="$TMPD" "$JOINED_AWK" "${files[@]}" || awkfail "span stream"
pfiles=(); sfiles=(); ifiles=()
for ((i = 0; i < ${#files[@]}; i++)); do pfiles+=("$TMPD/$i.p"); sfiles+=("$TMPD/$i.s"); ifiles+=("$TMPD/$i.i"); done
# Inline code span stream (2f4ml.30): each line of the plain stream becomes its code spans only,
# each written as \003<content> \003 (empty line if none, so line numbers hold). A run of N backticks
# opens a span closed by the next run of exactly N (CommonMark pairing, so ``a`b`` is one span and the
# prose between two spans is never one); an unpaired run is literal. Spans never cross lines.
awk -v dir="$TMPD" 'BEGIN {
  for (a = 1; a < ARGC; a++) { out = dir "/" (a - 1) ".i"; printf "" > out
    while ((getline s < ARGV[a]) > 0) { o = ""
      while (match(s, /`+/)) { n = RLENGTH; t = substr(s, RSTART + n); s = t; c = ""
        while (match(t, /`+/)) {
          if (RLENGTH == n) { o = o "\003" c substr(t, 1, RSTART - 1) " \003"; s = substr(t, RSTART + n); break }
          c = c substr(t, 1, RSTART + RLENGTH - 1); t = substr(t, RSTART + RLENGTH) } }
      print o > out }
    close(ARGV[a]); close(out) }
  exit }' "${pfiles[@]}" || awkfail "inline-span stream"

# Fail closed on grep too: rc 1 is "no match", rc 2+ is an error and must never read as clean.
grepfail() { echo "FAIL: grep error ($1)"; cat "$TMPD/grep.err" 2>/dev/null; exit 1; }
scan() {  # rule-id regex [strip-regex: a line hits only if regex still matches after every strip match is blanked]
  local fn n line left idx out rc
  local -a list
  if [ "${JQ:-0}" = 1 ]; then list=("${sfiles[@]}"); else list=("${pfiles[@]}"); fi
  # -a: a NUL byte must not turn a file into "binary file matches" with no lines (GNU grep).
  out="$(grep -a -nHE -- "$2" "${list[@]}" 2>"$TMPD/grep.err")"; rc=$?
  [ "$rc" -le 1 ] || grepfail "$1"
  while IFS=: read -r fn n line; do
    [ -n "$n" ] || continue
    if [ -n "${3:-}" ]; then
      left="$(printf '%s\n' "$line" | RE="$3" awk '{ gsub(ENVIRON["RE"], " "); print }')" || awkfail "strip for $1"
      grep -Eq -- "$2" <<< "$left" 2>"$TMPD/grep.err"; rc=$?
      [ "$rc" -le 1 ] || grepfail "$1 strip check"
      [ "$rc" -eq 0 ] || continue
    fi
    idx="${fn##*/}"; idx="${idx%.*}"
    hit "${files[$idx]}" "$n" "$1"
  done <<< "$out"
}

# grep -q prints nothing and grep -c prints only a match count: both are presence-only (2f4ml.21.6).
# The flag cluster is whole-word and may hold only letters that take no argument in BSD grep or
# ugrep (Claude Code's grep), so no glued argument (-ec, -fc, ugrep -tc/-Mc/-Oc/-gc/-Nq) can turn
# q or c into a pattern, file, type or glob and print matching lines (2f4ml.33). An allowlist, not
# a denylist: a new argument-taking option stays flagged until someone checks it.
# The exemption is per pipe stage (2f4ml.30): only a presence-only grep DIRECTLY after env is
# blanked, so a grep -q/-c later in the pipe, after `&`, in a comment or inside pgrep exempts nothing.
GQ='grep[[:space:]]+-[EFGHILPRUVabhilnorsvwxyz]*[qc][EFGHILPRUVabchilnoqrsvwxyz]*([[:space:]]|$)'
scan env-grep '(env|printenv)[[:space:]]*\|[[:space:]]*grep' '(env|printenv)[[:space:]]*\|[[:space:]]*'"${GQ}"
scan printenv '(^|[^[:alnum:]_])printenv([^[:alnum:]_]|$)'
scan value-fallback "\\$\\{${CLASS}:?-[^}]"
# A `#` never stops the scan: quotes are deleted before matching, so `echo '#' "$X"` and a real
# trailing comment look identical; any echo/printf line naming a secret variable is a hit.
scan echo-secret "(echo|printf).*\\$\\{?${CLASS}"
# env-dump (2f4ml.30): a command that prints every variable, bare or piped/redirected into
# ANYTHING (cut/awk print continuation lines of multi-line values) except a presence-only grep as
# the stage directly after it. Every line of the plain stream and every inline code span (a `\|`
# in a span is a table-cell pipe) first loses a leading prompt/list/key prefix (`$ `, `- `, `* `,
# `+ `, `> `, `1. `, `KEY: `; a JSON "key": "..." string arrives as key: ... once quotes are
# deleted), then is split into commands at ; && || & ) $( <( >( and each command is judged on its
# own. Its first stage (a redirection glued to a word, env>out, is split off first), after
# leading ( { ! then/do/else/if/elif/while/until (also glued to a subshell paren: if(env, !(env,
# {(env, then(env), NAME=value prefixes
# and the wrappers sudo/doas/command/exec/nohup/nice/builtin/time/stdbuf (with their -options and
# the values of value-taking ones: sudo -u NAME, nice -n 5, stdbuf -o L, time -o FILE, exec -a NAME;
# `command -v`/`-V` is a lookup, not a run), is a dump when it is:
# env (any path or \env) followed only by options (-u/-C/-P take a value, glued or not; -S runs a
# command, so not a dump), NAME=value words and redirections; with -i/-/--ignore-environment (a
# cluster of 0/v/i only) env prints only its NAME=value words, so it is a dump only when one of
# them holds a `$` expansion; bare set (redirections only); export, declare or typeset followed only
# by -/+ option clusters and redirections (a named variable is not a dump; -F lists function
# names only, so it is not one either, but -f prints function bodies, which can embed keys).
IFS= read -r -d '' DUMP_AWK <<'AWK' || true
function redir(t, op) { return t ~ (op ? REDIR "$" : REDIR) }
function dump(st,   n, t, i, w, name, clr, var) {
  gsub(/(^|[[:space:]])(then|do|else|if|elif|while|until|!|[{])?[(]+/, " ", st)
  gsub(SPL, " &", st)
  n = split(st, t); i = 1
  while (i <= n) { w = t[i]; sub(/^\\/, "", w); sub(/^.*\//, "", w)
    if (w ~ /^(then|do|else|if|elif|while|until|!|[{])$/) i++
    else if (w ~ WRAP) { i++
      while (i <= n && t[i] ~ /^-/) {
        if (w == "command" && t[i] ~ /^-[[:alpha:]]*[vV]/) return 0
        if ((w in VAL) && t[i] ~ ("^" VAL[w] "$")) i++
        i++ } }
    else if (t[i] ~ /^[A-Za-z_][A-Za-z0-9_]*=/) i++
    else break }
  if (i > n) return 0
  name = t[i]; sub(/^\\/, "", name); sub(/^.*\//, "", name)
  if (name !~ /^(env|export|declare|typeset|set)$/) return 0
  for (i++; i <= n; i++) {
    if (t[i] ~ /^#/) break
    if (redir(t[i], 0)) { if (redir(t[i], 1)) i++; continue }
    if (name == "set") return 0
    if (name == "env") {
      if (t[i] ~ /^(-u|--unset|-C|--chdir|-P)$/) { i++; continue }
      if (t[i] ~ /^(-S|--split-string)/) return 0
      if (t[i] ~ /^(-|-[0v]*i[0iv]*|--ignore-environment)$/) clr = 1
      if (t[i] ~ /^[A-Za-z_][A-Za-z0-9_]*=/) { if (t[i] ~ /[$]/) var = 1; continue }
      if (t[i] ~ /^-/) continue
      return 0 }
    if (t[i] ~ /^-[[:alpha:]]*F/) return 0
    if (t[i] !~ /^[-+][A-Za-z]+$/) return 0 }
  return !clr || var }
BEGIN { REDIR = "^[0-9]*(>>?|<|\005|\006>?|>[|])"; GQRE = "^[[:space:]]*" ENVIRON["GQ"]
  SPL = "[0-9]*(>>|>[|]|\006>|[<>\005\006])"
  WRAP = "^(sudo|doas|command|exec|nohup|nice|builtin|time|stdbuf)$"
  VAL["sudo"] = "-[uUgCDpRrtT]"; VAL["doas"] = "-[uC]"; VAL["nice"] = "-n"
  VAL["stdbuf"] = "-[ioe]"; VAL["time"] = "-[fo]"; VAL["exec"] = "-a"
  PFX = "^[[:space:]]*([$]|[-*+>]|[0-9]+[.)]|[A-Za-z_][A-Za-z0-9_.-]*:)[[:space:]]+" }
{ s = $0; found = 0
  if (FILENAME ~ /[.]i$/) gsub(/\\[|]/, "|", s)
  np = split(s, piece, "\003")
  for (p = 1; p <= np && !found; p++) { s = piece[p]
    while (match(s, PFX)) s = substr(s, RLENGTH + 1)
    gsub(/&&|\|\|/, "\n", s); gsub(/\|&/, "|", s); gsub(/[$<>][(]/, "\n", s)
    gsub(/>&/, "\005", s); gsub(/&>/, "\006", s); gsub(/[&;)]/, "\n", s)
    m = split(s, cmd, "\n")
    for (k = 1; k <= m; k++) {
      ns = split(cmd[k], stg, "|")
      if (ns && dump(stg[1]) && (ns == 1 || stg[2] !~ GQRE)) { found = 1; break } } }
  if (found) { f = FILENAME; sub(/.*\//, "", f); sub(/[.][^.]*$/, "", f)
    if (!((f ":" FNR) in seen)) { seen[f ":" FNR] = 1; print f ":" FNR } } }
AWK
dargs=()
for ((i = 0; i < ${#files[@]}; i++)); do dargs+=("${pfiles[$i]}" "${ifiles[$i]}"); done
dhits="$(GQ="$GQ" awk "$DUMP_AWK" "${dargs[@]}")" || awkfail "env-dump scan"
while IFS=: read -r idx n; do
  [ -n "$n" ] && hit "${files[$idx]}" "$n" env-dump
done <<< "$dhits"
GHOPT='([[:space:]]+-[^[:space:]]*([[:space:]]+[^-[:space:]][^[:space:]]*)?)*'  # gh/git flags, each with an optional value
# `>&` `&>` `>|` (2>&1, &>file, clobber) are redirects, not command boundaries; && || | |& ; still end the segment.
scan gh-token "(^|[^[:alnum:]_-])gh${GHOPT}[[:space:]]+auth${GHOPT}[[:space:]]+(token|status([^;|&]|[<>]&|&>|>\\|)*[[:space:]](-[^-h=[:space:]t]*t[[:alpha:]]*|--show-token))([^[:alnum:]_-]|\$)"
scan gh-token '(^|[^[:alnum:]_-])gh[[:space:]]+auth[[:space:]]+git-credential[[:space:]]+get([^[:alnum:]_-]|$)'
scan gh-token "(^|[^[:alnum:]_-])git${GHOPT}[[:space:]]+credential(-[[:alnum:]_-]+)?[[:space:]]+(fill|get)([^[:alnum:]_-]|\$)"
scan gh-token '(^|[^[:alnum:]_-])git-credential(-[[:alnum:]_-]+)?[[:space:]]+(fill|get)([^[:alnum:]_-]|$)'
scan gh-token '(^|[^[:alnum:]_-])gh[[:space:]]+config[[:space:]]+get([[:space:]]+[^;|&[:space:]]+)*[[:space:]]+oauth_token([^[:alnum:]_-]|$)'
# hosts.yml / gh-config-dir reads. HOSTS is a hosts.yml path (gh/hosts.yml, gh//hosts.yml,
# gh/./hosts.yml, $GH_CONFIG_DIR/hosts.yml); DIR is the config dir itself (recursive reads).
HOSTS='(gh|GH_CONFIG_DIR[}]?)/+(\./+)*hosts\.yml'
DIR='((\.config|XDG_CONFIG_HOME[}]?)/gh|GH_CONFIG_DIR[}]?)/*([^[:alnum:]_./-]|$)'
# UNAMB readers match anywhere before the path. AMB readers are ordinary English words, so
# they match only by ARGUMENT ADJACENCY: the reader (any non-word character, a /path/ prefix or a
# backslash before it) is followed only by argument tokens, then the path. An argument token is an
# option (-x, --x, --x=v, +N, +G, +/pat) with ONE optional value word after it (any word: `,`, `:`,
# oauth_token, 2), a redirect or process substitution (2>err, >out, <f, 2>&1, <(cmd)), or a
# path-like word (contains / ~ . $). A plain word with no preceding option ("the head OF
# ~/.config/gh/hosts.yml", "see more ABOUT gh/hosts.yml") breaks adjacency, so that prose is clean.
# diff and paste (two-file readers) may take one plain operand before the path.
UL='cat|tac|nl|bat|batcat|grep|egrep|fgrep|rg|ag|ack|sed|awk|uniq|od|hexdump|yq|jq|strings|xxd|base64|cp|tee|dd'
AL='less|more|head|tail|sort|cut|paste|fold|column|diff|pr'
UNAMB="(${UL})"
AMB="(${AL})"
SP2=$(printf '\002')
ARG='([[:space:]]+([0-9&]*[<>]+[[:space:]]+[^[:space:]]+|[-+][^[:space:]]*([[:space:]]+[^[:space:]]+)?|[^[:space:]]*[<>][^[:space:]]*|:::|[^[:space:]]*[/~.$`'"$SP2"'][^[:space:]]*|[^[:alnum:][:space:]]+|[0-9]+))*'
# glob in the first component of a gh config dir path (hosts.*, h*, host?.yml)
GLOB='((\.config|XDG_CONFIG_HOME[}]?)/gh|GH_CONFIG_DIR[}]?)/+[^[:space:]/;|&]*[*?[{]'
for T in "$HOSTS" "$DIR" "$GLOB"; do
  scan gh-token '(^|[^[:alnum:]_-])'"${UNAMB}"'[[:space:]]+[^;|&]*'"${T}"
  for JQ in 0 1; do  # plain stream, and the span stream (quoted/$()/backtick spans as one token)
    scan gh-token '(^|[^[:alnum:]_-])'"${AMB}${ARG}"'[[:space:]]+[^[:space:];|&]*'"${T}"
    scan gh-token '(^|[^[:alnum:]_-])(diff|paste)'"${ARG}"'([[:space:]]+[^[:space:]]+)?[[:space:]]+[^[:space:];|&]*'"${T}"
  done
  JQ=0
done
# find: a hosts.yml/config-dir find that execs a reader (also behind sudo/env/sh -c or a backslash),
# or pipes into xargs <reader>.
RD="([^[:space:]]*/|\\\\)?(${UL}|${AL})([^[:alnum:]_-]|\$)"
EX='(([^[:space:]]*/)?(sudo|doas|env|nice|nohup|timeout|stdbuf|time|command)[[:space:]]+(-[^[:space:]]*[[:space:]]+)*)*((sh|bash|dash|zsh)[[:space:]]+-[[:alpha:]]*c[[:space:]]+)?'
HY='(hosts\.(yml|[*?])|host[*?])'
FA='([^;&]|[<>]&)*'
scan gh-token '(^|[^[:alnum:]_-])find[[:space:]]+[^;|&]*'"${DIR}"'[^;|&]*hosts\.yml'
scan gh-token '(^|[^[:alnum:]_-])find[[:space:]]+[^;|&]*('"${DIR}"'|'"${HY}"')[^;|&]*-(exec|execdir|ok|okdir)[[:space:]]+'"${EX}${RD}"
scan gh-token '(^|[^[:alnum:]_-])find[[:space:]]+'"${FA}"'('"${DIR}"'|'"${HY}"')'"${FA}"'\|[[:space:]]*xargs[^;|&]*[[:space:]]'"${RD}"
# recursive credential hunts over a parent of the gh config dir (grep -r, or rg/ag/ack which recurse by default)
HROOT='(~|~/\.config|\$HOME|\$\{HOME\}|\$XDG_CONFIG_HOME|\$\{XDG_CONFIG_HOME\})'
PAT='([Oo][Aa][Uu][Tt][Hh]|[Tt][Oo][Kk][Ee][Nn])'
scan gh-token '(^|[^[:alnum:]_-])(grep|egrep|fgrep)[[:space:]]+([^;|&]*[[:space:]])?(-[[:alpha:]]*[rR][[:alpha:]]*|--recursive|--dereference-recursive)[[:space:]]+[^;|&]*'"${PAT}"'[^;|&]*[[:space:]]'"${HROOT}"'/*([[:space:]]|$)'
scan gh-token '(^|[^[:alnum:]_-])(rg|ag|ack)[[:space:]]+[^;|&]*'"${PAT}"'[^;|&]*[[:space:]]'"${HROOT}"'/*([[:space:]]|$)'
scan gh-token "<[[:space:]]*[^[:space:]]*${HOSTS}"

if [ "$fail" -ne 0 ]; then echo "FAIL"; exit 1; fi
echo "PASS: no secret-printing patterns in skills/ hooks/"
