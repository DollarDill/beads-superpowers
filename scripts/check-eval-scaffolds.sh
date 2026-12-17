#!/usr/bin/env bash
# Guard: eval scaffolds run as the user, OUTSIDE the eval sandbox
# (`claude plugin eval --scaffold`), so a scaffold may only write fixture
# files. Outside heredoc bodies a scaffold may contain only:
#   the shebang `#!/usr/bin/env bash` (line 1), `set -euo pipefail`,
#   comments, blank lines, `mkdir -p <rel>...`, `cat > <rel> <<'TAG'`
#   (quoted tag, so the body is never expanded) and the heredoc terminator.
# <rel> = [A-Za-z0-9._/-] only: no leading /, no .. segment, no $ or backtick.
# Heredoc bodies are file content and are not inspected (one exception: .git/HEAD).
#
# .git (2f4ml.20.27): git runs commands a repo's own .git names (a
# core.fsmonitor in .git/config runs on any later git status in the fixture dir;
# .git/hooks run on commit), so any path with a segment equal to .git in any
# letter case (macOS filesystems are case-insensitive) fails, at any depth, as a
# file or a dir. Allowed, at the top level only: mkdir -p of exactly .git,
# .git/objects, .git/refs, .git/refs/heads, and cat > .git/HEAD whose body is
# checked to be exactly one line `ref: refs/heads/<name>`, <name> of
# [A-Za-z0-9._/-] with no .. segment and no leading or trailing /. That is all
# git needs to report the fixture's branch (with no commits).
# A valid HEAD plus objects/ and refs/ make ANY dir a git dir (a bare repo, no
# .git segment, whose own config git then obeys), so outside those exact paths a
# segment equal to HEAD, objects or refs, any case and depth, fails too.
# A SKILL.md (any case) inside an eval tree fails: harness skill discovery keys on
# SKILL.md, so a fixture copy would load as a real skill.
# An evals.json (any case) inside an eval tree fails: claude plugin eval ignores it
# (only case folders run), so it would be a silently dead eval (stress-test branches 3 and 5).
# Claude project config fails the same way: a .claude segment, .mcp.json,
# CLAUDE.md or CLAUDE.local.md, any case and depth. The eval never loads it, but
# a later claude -p in a kept (--keep-temp) fixture dir runs its hooks and MCP
# servers untrusted.
#
# One exception (user decisions 2026-11-01, D T9, and 2026-11-02, D T8): the eval
# runner seeds its sandbox HOME as a git repo (<sandbox>/home/.git; the run's cwd
# is home/cwd), and diagnosing-superpowers refuses a workspace inside a git work
# tree. So each scaffold in the explicit HOMEGIT_SCAFFOLDS list below, two
# exact paths resolved against this repo (skills/diagnosing-superpowers/evals/
# dg-canary-issue-and-bundle/ and .../dg-refuses-placeholder-summary/), may hold,
# once per file, exactly the HOMEGIT_LINE below:
# when HOME is a runner sandbox home (.../e-XXXXXX/home on macOS, .../claude-eval-
# XXXXXX/home elsewhere) it renames $HOME/.git, otherwise it exits 1 untouched,
# so a manual run can never move a real ~/.git. The runner starts a scaffold with
# HOME set to that sandbox home. Any other $HOME, absolute or .. use, in those
# two scaffolds or any other, still fails.
#
# Before any line rule, a scaffold holding any control byte other than tab and
# newline (NUL, CR, ESC, DEL, ...) fails whole: macOS awk ends a record at a NUL,
# so the rest of that line would never be compared while bash still runs it.
#
#
# The eval runs whatever case.yaml's context.scaffold_script names, and reads
# case.yaml with a full YAML parser. So no YAML spelling is parsed here: every
# case.yaml must be byte-for-byte the canonical text
#   schema_version: "1.1" / name: <its dir> / context: / scaffold_script: scaffold.sh
# which names the scaffold.sh beside it — a file this guard scans.
#
# Usage: check-eval-scaffolds.sh [FILE...]
#   no args: every TRACKED entry in the repo (git ls-files -s), because the
#     eval discovers any directory named evals anywhere in the plugin. Paths
#     must be printable ASCII; inside any evals/ tree (any depth, any case) no
#     symlink or gitlink, no case-variant of case.yaml/scaffold.sh, each
#     case.yaml canonical, each scaffold.sh scanned; and the manifest may not
#     set experimental.evals. Also: .claude-plugin/plugin.json must exist (a
#     root plugin.json is checked too), no gitlink anywhere, and every
#     canonical case.yaml's scaffold.sh must be tracked.
#   FILE...: those scaffolds, plus any case.yaml beside each one.
#
# Scope: this guards TRACKED content, i.e. what a commit can introduce. The
# eval also walks untracked files on disk, which this guard does not see:
# gitignored probes (.internal/evals/calib — check each by explicit path
# before its first run), worktrees under .worktrees/, untracked targets of a
# tracked symlink outside evals trees, and a clone whose path has an `evals`
# ancestor. Run --scaffold only from a checkout whose untracked content you trust.
# It also assumes the eval targets the repo root (`claude plugin eval .`):
# aiming it at a subdirectory with its own .claude-plugin/plugin.json makes
# that directory the plugin root, and its manifest is not checked here.
set -uo pipefail
# Byte-wise comparisons everywhere: a UTF-8 locale lets awk treat invisible
# characters (U+200B, U+FEFF, U+00AD, U+2060) as equal to nothing.
export LC_ALL=C
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

rc=0
check_case_yaml() {  # file label
  local dir; dir="$(basename "$(dirname "$1")")"
  if ! printf 'schema_version: "1.1"\nname: %s\ncontext:\n  scaffold_script: scaffold.sh\n' "$dir" | cmp -s - "$1"; then
    echo "EVAL-SCAFFOLD: $2:0: not the canonical case.yaml (schema_version \"1.1\", name: $dir, context.scaffold_script: scaffold.sh)"
    rc=1
  fi
}

files=()
if [ $# -gt 0 ]; then
  for f in "$@"; do
    files+=("$f")
    sib="$(dirname "$f")/case.yaml"
    if [ -f "$sib" ]; then check_case_yaml "$sib" "${sib#"$REPO_ROOT"/}"; fi
  done
else
  # The eval discovers cases far beyond top-level evals/ (2.1.310): any
  # directory named evals anywhere in the plugin (16 levels deep), symlinked
  # directories, a case.yaml opened case-insensitively on APFS, and an eval dir
  # moved by the manifest. So scan every tracked entry in the repo.
  # The tool reads .claude-plugin/plugin.json, else a root plugin.json (when
  # the first is absent or .claude-plugin is a file); either may set
  # experimental.evals. Require the first and check both.
  check_manifest() {  # file label
    if ! python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); e=d.get("experimental"); sys.exit(1 if isinstance(e, dict) and "evals" in e else 0)' "$1" 2>/dev/null; then
      echo "EVAL-SCAFFOLD: $2:0: manifest sets experimental.evals or is unreadable (moves the eval dir out of the guard's view)"; rc=1
    fi
  }
  if [ -f "$REPO_ROOT/.claude-plugin/plugin.json" ]; then
    check_manifest "$REPO_ROOT/.claude-plugin/plugin.json" .claude-plugin/plugin.json
  else
    echo "EVAL-SCAFFOLD: .claude-plugin/plugin.json:0: manifest missing (the eval would fall back to a root plugin.json)"; rc=1
  fi
  if [ -e "$REPO_ROOT/plugin.json" ]; then check_manifest "$REPO_ROOT/plugin.json" plugin.json; fi
  # No associative arrays or mapfile: the guard runs under macOS /bin/bash 3.2
  # (xyk01). Tracked scaffold paths are printable ASCII (checked below), so a
  # newline-delimited list is an exact set.
  tracked_scaffold=$'\n'
  case_dirs=()
  if ! git -C "$REPO_ROOT" ls-files -s -- . >/dev/null; then
    echo "FAIL: git ls-files failed under $REPO_ROOT"; exit 1
  fi
  entries=()
  while IFS= read -r -d '' e; do entries+=("$e"); done < <(git -C "$REPO_ROOT" ls-files -s -z -- .)
  for e in ${entries[@]+"${entries[@]}"}; do
    mode="${e%% *}"; p="${e#*$'\t'}"
    # Delete every printable ASCII byte (0x20-0x7E); anything left is bad. The
    # 'x' sentinel is appended AFTER tr, so a leftover trailing newline is not
    # stripped by $(...).
    if [ "$(printf '%s' "$p" | tr -d ' -~'; printf x)" != x ]; then
      echo "EVAL-SCAFFOLD: $(printf '%q' "$p"):0: non-printable or non-ASCII byte in tracked path"; rc=1; continue
    fi
    in_tree=0
    case "/$(printf '%s' "$p" | tr '[:upper:]' '[:lower:]')/" in */evals/*) in_tree=1 ;; esac
    if [ "$in_tree" = 0 ]; then
      # A gitlink anywhere hides its submodule's files (and any evals/ tree
      # inside it) from git ls-files, while the eval walks the checkout.
      if [ "$mode" = 160000 ]; then
        echo "EVAL-SCAFFOLD: $p:0: gitlink (submodule): its files are invisible to this guard"; rc=1
      fi
      continue
    fi
    if [ "$mode" = 120000 ] || [ "$mode" = 160000 ]; then
      echo "EVAL-SCAFFOLD: $p:0: symlink or gitlink inside an eval tree"; rc=1; continue
    fi
    base="${p##*/}"; lower="$(printf '%s' "$base" | tr '[:upper:]' '[:lower:]')"
    case "$base" in
      case.yaml) check_case_yaml "$REPO_ROOT/$p" "$p"; case_dirs+=("${p%/*}") ;;
      scaffold.sh) files+=("$REPO_ROOT/$p"); tracked_scaffold+="$p"$'\n' ;;
      *) if [ "$lower" = case.yaml ] || [ "$lower" = scaffold.sh ]; then
           echo "EVAL-SCAFFOLD: $p:0: case-variant of case.yaml or scaffold.sh"; rc=1
         elif [ "$lower" = skill.md ]; then
           echo "EVAL-SCAFFOLD: $p:0: SKILL.md inside an eval tree (it would load as a skill)"; rc=1
         elif [ "$lower" = evals.json ]; then
           echo "EVAL-SCAFFOLD: $p:0: evals.json is ignored by claude plugin eval; convert to case folders"; rc=1
         fi ;;
    esac
  done
  # A canonical case.yaml runs the scaffold.sh beside it: that file must be
  # tracked, or the guard never read what would run.
  for d in ${case_dirs[@]+"${case_dirs[@]}"}; do
    if [[ "$tracked_scaffold" != *$'\n'"$d/scaffold.sh"$'\n'* ]]; then
      echo "EVAL-SCAFFOLD: $d/case.yaml:0: its scaffold.sh is not tracked"; rc=1
    fi
  done
  if [ "${#files[@]}" -eq 0 ]; then
    echo "FAIL: no scaffolds scanned under $REPO_ROOT"; exit 1
  fi
fi

HOMEGIT_ROOT="$(cd "$REPO_ROOT" && pwd -P)"
HOMEGIT_SCAFFOLDS=(
  "$HOMEGIT_ROOT/skills/diagnosing-superpowers/evals/dg-canary-issue-and-bundle/scaffold.sh"
  "$HOMEGIT_ROOT/skills/diagnosing-superpowers/evals/dg-refuses-placeholder-summary/scaffold.sh"
)
# shellcheck disable=SC2016  # the exempt line is literal text, compared byte for byte
HOMEGIT_LINE='case "$HOME" in */e-[[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]]/home|*/claude-eval-[[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]][[:alnum:]]/home) if [ -e "$HOME/.git" ]; then mv -f "$HOME/.git" "$HOME/.git-runner-off"; fi ;; *) echo "scaffold: HOME is not an eval sandbox home; refusing to run" >&2; exit 1 ;; esac'
for f in "${files[@]}"; do
  if [ ! -f "$f" ]; then echo "EVAL-SCAFFOLD: $f:0: no such file"; rc=1; continue; fi
  label="${f#"$REPO_ROOT"/}"
  if [ "$(tr -d '\011\012\040-\176\200-\377' < "$f" | wc -c | tr -d ' ')" != 0 ]; then
    echo "EVAL-SCAFFOLD: $label:0: control byte (NUL, CR or other, not tab or newline) in scaffold"; rc=1; continue
  fi
  hg=0
  real="$(cd "$(dirname "$f")" 2>/dev/null && pwd -P)/$(basename "$f")"
  for exempt in "${HOMEGIT_SCAFFOLDS[@]}"; do
    if [ "$real" = "$exempt" ]; then hg=1; fi
  done
  awk -v F="$label" -v HG="$hg" -v HGLINE="$HOMEGIT_LINE" '
    function bad(reason) { printf "EVAL-SCAFFOLD: %s:%d: %s\n", F, NR, reason; err = 1 }
    function path_ok(p) {
      if (p ~ /^-/) { bad("option-shaped path"); return 0 }
      if (p ~ /[$`]/) { bad("expansion in path"); return 0 }
      if (p ~ /^\//) { bad("absolute path"); return 0 }
      if (p ~ /(^|\/)\.\.(\/|$)/) { bad("parent-dir segment"); return 0 }
      if (p !~ /^[A-Za-z0-9._\/-]+$/) { bad("disallowed path characters"); return 0 }
      return 1
    }
    function has_git(p) { return ("/" tolower(p) "/") ~ /\/\.git\// }
    function seg_ok(p, isdir,  l) {
      l = "/" tolower(p) "/"
      if (l ~ /\/(\.claude|\.mcp\.json|claude\.md|claude\.local\.md)\//) bad("disallowed Claude project config")
      if (isdir && (p == ".git" || p == ".git/objects" || p == ".git/refs" || p == ".git/refs/heads")) return
      if (!isdir && p == ".git/HEAD") return
      if (has_git(p)) bad("disallowed .git path")
      else if (l ~ /\/(head|objects|refs)\//) bad("disallowed git-dir marker (HEAD, objects, refs)")
    }
    function head_ok(l,  n) {
      if (l !~ /^ref: refs\/heads\/[A-Za-z0-9._\/-]+$/) return 0
      n = substr(l, 17)
      return n !~ /(^|\/)\.\.(\/|$)/ && n !~ /^\// && n !~ /\/$/
    }
    inhd {
      if ($0 == term) {
        if (headchk && hdlines == 0) bad("bad .git/HEAD body (exactly one line: ref: refs/heads/<name>)")
        inhd = 0; headchk = 0; next
      }
      if (headchk && (++hdlines > 1 || !head_ok($0))) bad("bad .git/HEAD body (exactly one line: ref: refs/heads/<name>)")
      next
    }
    NR == 1 { if ($0 != "#!/usr/bin/env bash") bad("line 1 must be #!/usr/bin/env bash"); next }
    /^[ \t]*$/ || /^[ \t]*#/ { next }
    $0 == "set -euo pipefail" { next }
    HG == 1 && $0 == HGLINE && !hgseen { hgseen = 1; next }
    $1 == "mkdir" && $2 == "-p" && NF >= 3 {
      for (i = 3; i <= NF; i++) { path_ok($i); seg_ok($i, 1) }
      next
    }
    $1 == "cat" && $2 == ">" && NF == 4 && $4 ~ /^<</ {
      path_ok($3); seg_ok($3, 0)
      if ($3 == ".git/HEAD") { headchk = 1; hdlines = 0 }
      tag = $4; sub(/^<</, "", tag)
      if (tag !~ /^\047[A-Za-z_]+\047$/) { bad("unquoted heredoc tag"); exit }
      gsub(/\047/, "", tag); term = tag; inhd = 1; start = NR
      next
    }
    { bad("disallowed command") }
    END {
      if (inhd) { printf "EVAL-SCAFFOLD: %s:%d: unterminated heredoc\n", F, start; err = 1 }
      exit err
    }' "$f" || rc=1
done
exit "$rc"
