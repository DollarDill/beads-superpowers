# GitHub issues

Issues and comments go only to `DollarDill/beads-superpowers`. Every `gh`
line here names the host (github.com), so `GH_HOST` cannot redirect it;
the search, issue and comment lines also name the repository. A URL in
place of an issue number would override `--repo`, so the comment command
accepts digits only. A contract test pins these lines against plain or
accidental change; deliberate obfuscation is left to code review.
Use `gh` when it is installed and authenticated; it handles auth, rate
limits, and JSON. Fall back to the public API with curl, then to a URL
your partner opens.

## Auth check

Presence only; never print the token. Exit status 0 means `gh` is
authenticated for github.com:

```bash
gh auth status --hostname github.com >/dev/null 2>&1
```

The posting account for the approval prompt (prints a login, not a token):

```bash
gh api --hostname github.com user --jq .login
```

## Search terms

Search only after your partner says yes to the exact terms (SKILL.md step
5); this covers `gh`, curl and the hand-over URL alike. Terms are
`beads-superpowers:` skill names (never a third-party or proprietary skill
name) plus words from this fixed list, never copied from transcript or
report text:

`did not fire`, `fired late`, `wrong skill`, `ignored plan`, `repeated work`, `re-read`, `loop`, `slow`, `expensive`, `tokens`, `compaction`, `hook`, `error`, `hang`, `subagent`, `worktree`, `bead`, `install`

## Search

Search takes `--repo OWNER/REPO` but no host flag, so `GH_HOST=github.com`
sets the host on the same line:

```bash
GH_HOST=github.com gh search issues --repo DollarDill/beads-superpowers --limit 10 "<terms>" \
  --json number,state,title --jq '.[] | "\(.number)\t\(.state)\t\(.title)"'
```

Without `gh` (unauthenticated, 10 requests a minute):

```bash
curl -s -H "Accept: application/vnd.github+json" \
  "https://api.github.com/search/issues?q=repo:DollarDill/beads-superpowers+is:issue+<url-encoded terms>&per_page=10" \
  | jq -r '.items[] | "\(.number)\t\(.state)\t\(.title)"'
```

Without curl, hand over `https://github.com/DollarDill/beads-superpowers/issues?q=<terms>`.

## File

Each command sets `W` to the workspace's absolute path. Write a leading `~` as `$HOME`:
a `~` inside quotes is not expanded. `h` hashes with `shasum -a 256`, or
`sha256sum` (same output) when that is missing; with neither, every check
refuses.

The draft is `issue/title.txt` and `issue/body.md`, or `issue/comment.md`,
scrubbed and shown per SKILL.md step 5. The approval record lives in
`$W/approval/`, outside `issue/` and the bundle. Each record covers exactly
the files its command sends. The command copies those files into a fresh
private directory, hashes the copies, and sends the copies only if the
hashes equal the record, so a record for other files, a missing or extra
entry, or a change before the copy refuses, and a change after the copy
never reaches GitHub. It removes the copies afterwards.

At approval of an issue:

```bash
W="$HOME/<workspace path after ~/>"
h() { if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$@"; elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else return 1; fi; }
umask 077
mkdir -p "$W/approval"
(cd "$W/issue" && h title.txt body.md) > "$W/approval/issue.sha256"
```

File with exactly this command; the title is read from the approved copy,
never retyped:

```bash
W="$HOME/<workspace path after ~/>"
h() { if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$@"; elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else return 1; fi; }
umask 077
S="$(mktemp -d)"
if [ -d "$S" ] && cp -f "$W/issue/title.txt" "$W/issue/body.md" "$S/" && [ -s "$W/approval/issue.sha256" ] && [ "$(cd "$S" && h title.txt body.md)" = "$(cat "$W/approval/issue.sha256")" ]; then
  gh issue create --repo github.com/DollarDill/beads-superpowers --title "$(cat "$S/title.txt")" --body-file "$S/body.md" --label bug
else
  echo "refused: not the approved files" >&2
fi
if [ -d "$S" ]; then rm -f "$S/title.txt" "$S/body.md"; rmdir "$S"; fi
```

To comment, `<n>` is the bare issue number from the search results, digits only, never a URL.
At approval of a comment on issue `<n>` (the record covers the number too):

```bash
W="$HOME/<workspace path after ~/>"
h() { if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$@"; elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else return 1; fi; }
umask 077
mkdir -p "$W/approval"
printf '%s\n' "<n>" > "$W/approval/issue-number"
{ (cd "$W/issue" && h comment.md) && (cd "$W/approval" && h issue-number); } > "$W/approval/comment.sha256"
```

Comment with exactly this command, which takes `<n>` only from the approved
copy of the record:

```bash
W="$HOME/<workspace path after ~/>"
h() { if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$@"; elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else return 1; fi; }
umask 077
S="$(mktemp -d)"
if [ -d "$S" ] && cp -f "$W/issue/comment.md" "$W/approval/issue-number" "$S/" && [ -s "$W/approval/comment.sha256" ] && [ "$(cd "$S" && h comment.md issue-number)" = "$(cat "$W/approval/comment.sha256")" ]; then
  n="$(cat "$S/issue-number")"
  case "$n" in
    ''|*[!0-9]*) echo "refused: not a bare issue number" >&2 ;;
    *) gh issue comment "$n" --repo github.com/DollarDill/beads-superpowers --body-file "$S/comment.md" ;;
  esac
else
  echo "refused: not the approved files" >&2
fi
if [ -d "$S" ]; then rm -f "$S/comment.md" "$S/issue-number"; rmdir "$S"; fi
```

For a location outside your home directory, set `W` to its absolute path.

The label is `bug` only. GitHub drops labels silently when the reporter
lacks push access, so it lands only for collaborators; the template footer
still marks the issue as skill-filed. `gh` cannot attach the bundle archive
(its attach option takes images and video only, and is never used here):
give your partner the bundle path to attach through the browser after the
issue exists.

Without `gh`, hand over a prefilled link on the `bug_report.yml` form,
whose first question takes the body. Your partner answers the other two.
Build it only from the scrubbed files, after re-reading them, confirming
they match the approved text exactly, and re-running the backstop scan
(SKILL.md step 5):

```
https://github.com/DollarDill/beads-superpowers/issues/new?template=bug_report.yml&title=<url-encoded title>&what=<url-encoded body>
```

GitHub rejects URLs over about 8,000 characters; past that, send the link
with the title only and tell your partner to paste the body from the file.
A comment without `gh` is pasted by your partner from the scrubbed
`comment.md`, after the same re-read and backstop scan.
