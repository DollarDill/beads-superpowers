# GitHub issues

Issues and comments go only to `DollarDill/beads-superpowers`. Every `gh`
line here names the host (github.com), so `GH_HOST` cannot redirect it,
and the repository. A URL in place of an issue number would override
`--repo`, so the comment command accepts digits only.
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

The draft is `<workspace>/issue/title.txt` and `<workspace>/issue/body.md`
(or `comment.md`), scrubbed and shown per SKILL.md step 5. At approval,
record the sums outside `issue/` and the bundle, so the record is not a
post-CLEAN change (list `comment.md` instead for a comment):

```bash
mkdir -p "<workspace>/approval"
shasum -a 256 "<workspace>/issue/title.txt" "<workspace>/issue/body.md" > "<workspace>/approval/sha256"
```

File with exactly this command: it re-checks the sums and files only on a
match. The title is read from the scrubbed file, never retyped.

```bash
if shasum -a 256 -c "<workspace>/approval/sha256"; then
  gh issue create --repo github.com/DollarDill/beads-superpowers --title "$(cat "<workspace>/issue/title.txt")" --body-file "<workspace>/issue/body.md" --label bug
else
  echo "refused: files changed since approval" >&2
fi
```

To comment, `<n>` is the bare issue number from the search results, digits only, never a URL.
At approval, write it to `<workspace>/approval/issue-number`. Comment with
exactly this command, which reads `<n>` only from that record:

```bash
n="$(cat "<workspace>/approval/issue-number")"
case "$n" in
  ''|*[!0-9]*) echo "refused: not a bare issue number" >&2 ;;
  *)
    if shasum -a 256 -c "<workspace>/approval/sha256"; then
      gh issue comment "$n" --repo github.com/DollarDill/beads-superpowers --body-file "<workspace>/issue/comment.md"
    else
      echo "refused: files changed since approval" >&2
    fi ;;
esac
```

The label is `bug` only. GitHub drops labels silently when the reporter
lacks push access, so it lands only for collaborators; the template footer
still marks the issue as skill-filed. `gh` cannot attach files: give your
partner the bundle path to attach through the browser after the issue
exists.

Without `gh`, hand over a prefilled link on the `bug_report.md` template,
which applies the `bug` label for any reporter. Build it only from the
scrubbed files, after re-reading them, confirming they match the approved
text exactly, and re-running the backstop scan (SKILL.md step 5):

```
https://github.com/DollarDill/beads-superpowers/issues/new?template=bug_report.md&title=<url-encoded title>&body=<url-encoded body>
```

GitHub rejects URLs over about 8,000 characters; past that, send the link
with the title only and tell your partner to paste the body from the file.
A comment without `gh` is pasted by your partner from the scrubbed
`comment.md`, after the same re-read and backstop scan.
