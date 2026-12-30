#!/usr/bin/env bash
# orient.sh — getting-up-to-speed Phase 1 data gatherer. RAW DATA ONLY: no verdicts,
# no freshness classification, no advisory language. Judgment (continuity, freshness,
# scale-path choice) stays with the agent in Phases 3-4 — this script only gathers.
# Invocation: bash scripts/orient.sh   (read-only; safe anywhere, exits 0 always)
set -uo pipefail

echo "== scale =="
TRACKED=$(git ls-files 2>/dev/null | wc -l | tr -d ' '); echo "tracked=$TRACKED"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && echo "git=1" || echo "git=0"

if ! command -v bd >/dev/null 2>&1 || ! bd ready -n 1 >/dev/null 2>&1; then
    echo "== ledger =="; echo "SKIP (bd absent or no beads workspace)"
    echo "== ready ==";  echo "SKIP"
    echo "== in-progress =="; echo "SKIP"
    echo "== blocked =="; echo "SKIP"
    echo "== memories =="; echo "SKIP"
else
    echo "== ledger =="
    bd count --by-status 2>/dev/null | head -10
    bd count --by-priority 2>/dev/null | head -10
    echo "== ready =="
    bd ready -n 10 2>/dev/null | head -14
    echo "== in-progress =="
    bd query "status=in_progress" -n 10 2>/dev/null | head -12
    echo "== blocked =="
    bd blocked 2>/dev/null | head -12
    echo "== memories =="
    if ! command -v python3 >/dev/null 2>&1; then
        # Visible degradation, never a silent partial digest: a truncated-body parse
        # detects only 19 of 71 hazard rules (27%) while reading as complete.
        printf 'digest requires python3 — showing count only\n'
        bd memories 2>/dev/null | head -1
        printf 'search: bd memories <keyword> · fetch: bd recall <key>\n'
    else
# shellcheck disable=SC2016  # the markdown-style backticks around {k} are literal Python print output, not bash command substitution; single quotes are intentional to keep the whole python3 -c script opaque to bash
bd memories --json 2>/dev/null | python3 -I -c '
import json,sys,re,unicodedata
d=json.load(sys.stdin); items={}
def absorb(o):
    if isinstance(o,dict):
        for k,v in o.items():
            if isinstance(v,str): items[k]=v
            else: absorb(v)
    elif isinstance(o,list):
        for e in o: absorb(e)
absorb(d)
haz,cor,pref=[],[],[]
_HAZ=re.compile(r"\b(never|always|do not|dont)\b",re.I)
# Read-side defence in depth: the write-side memory-curator kernel is the
# primary control. A memory body that may hold a credential prints no gist at
# all, only a pointer to bd recall: masking by shape kept leaking new shapes
# (prose such as "the password is x" has no shape), so the digest withholds
# instead (beads-superpowers-2f4ml.20.19). _cred fails closed: it over-withholds
# some ordinary words (secretary, pwd, monkey: x) rather than leak. pass, sess
# and auth are too common in prose to count alone ("tests pass", "session"), so
# they count only in a credential context: an operator after the name, a CLI
# flag, or a credential suffix.
# This whole block sits inside a bash single-quoted python3 -c "..." script, so
# it holds no single-quote character; \x27 stands in for one where needed.
_MASK="[REDACTED]"
# Branch 1 matches a full BEGIN..END block. Branch 2 is the fallback for
# when no END marker follows the header: it redacts from the header to
# the end of the string, not just the header label, so key bytes can
# never survive merely because no END line was captured. The vendor token
# branches each start at a literal prefix and run one character class, so a
# search stays linear: sk- (sk-proj-, sk-ant-api03-), sk_/rk_ live and test
# keys, Slack xox tokens and webhooks, GitHub gh?_ and github_pat_, GitLab
# glpat-, Google AIza, npm_, AWS AKIA. sk- matches with any character before
# it (Xsk-...) but needs an unbroken run of 20 after at most six short
# hyphen-ended segments (proj-, ant-, api03-): a hyphenated phrase such as
# task-scheduler-cleanup or ask-the-user never has one, a token does. A digit
# rule would miss letter-only tokens. The underscore forms and npm_ need a
# non-alphanumeric before them.
_SECRET=re.compile(r"(-----BEGIN [A-Z ]*PRIVATE KEY-----.*?-----END [A-Z ]*PRIVATE KEY-----|-----BEGIN [A-Z ]*PRIVATE KEY-----.*"
    r"|sk-(?:[A-Za-z0-9_]{1,19}-){0,6}[A-Za-z0-9_]{20}[A-Za-z0-9_-]*|(?<![A-Za-z0-9])sk-[A-Za-z0-9_-]{20,}|(?<![A-Za-z0-9])[sr]k_(?:live|test)_[A-Za-z0-9]{10,}"
    r"|xox[a-z]-[A-Za-z0-9-]{10,}|(?i:hooks\.slack\.com/services/)\S*"
    r"|gh[oprsu]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|glpat-[A-Za-z0-9_-]{10,}"
    r"|AIza[0-9A-Za-z_-]{30,}|(?<![A-Za-z0-9])npm_[A-Za-z0-9]{30,}|AKIA[0-9A-Z]{16})")
# An operator after a name: optional quotes, backslashes (escaped JSON such as
# pass\":), ] or markdown emphasis (**pass**:), optional space, then = or :
# (which also starts => and :=).
_OP=r"[\\\"\x27\]*]{0,4}\s{0,8}[=:]"
# Credential indicators, case-insensitive. Every branch is a literal or a
# bounded run, so a search stays linear on long bodies. In order: credential
# words anywhere; a pass/sess/auth name followed by an operator (db_pass:,
# DBPASS=, pass = x, sessionid=, x-auth:); a CLI flag ending in pass or auth
# (--pass, --db-pass, --auth); session or auth with a credential suffix
# (session_id, auth token);
# pwd opening or closing a name run; pw/cred/creds as a whole segment; sid
# followed by an operator; a compound key name with an optional separator (api
# key, aws.access.key, ssh-key); any word ending in key or keys followed by an
# operator.
_CRED_I=re.compile(r"token|secret|passw|pass[\s_.-]*(?:phrase|code|word)|[a-z0-9_-]\.eyj|ya29\.|[\x00-\x08\x0e-\x1f\x7f-\x84\x86-\x9f]|passphrase|credential|bearer|cookie|jwt|oauth|apikey|authori[sz]"
    r"|(?:pass|sess|auth)[a-z0-9_.-]{0,16}"+_OP+
    r"|(?<![a-z0-9-])--?[a-z0-9_.-]{0,32}(?:pass|auth)"
    r"|session[\s_.-]?(?:id|key|token|cookie|secret)"
    r"|auth[\s_.-]?(?:token|key|header|code|secret)"
    r"|(?<![a-z0-9])pwd|pwd(?![a-z0-9])"
    r"|(?<![a-z0-9])(?:pw|creds?)(?![a-z0-9])"
    r"|(?<![a-z0-9])sid"+_OP+
    r"|(?:api|access|private|secret|encryption|signing|session|ssh|deploy|licen[cs]e|master)[\s_.-]{0,2}key"
    r"|keys?"+_OP,re.I)
# camelCase segments, case-sensitive: mysqlPwd, dbPw, dbCreds, and userSid only
# with an operator. A camelCase Pass, Sess or Auth name with an operator or a
# credential suffix is already caught above (dbPass=, authKey).
_CRED_CAMEL=re.compile(r"ASIA[0-9A-Z]{8}|[a-z0-9](?:Pwd|PWD|Pw|PW|Cred|CRED)|[a-z0-9](?:Sid|SID)"+_OP)
# The starts of known tokens, and phrases that give a password, a PIN or a signature. The session
# start has the same list, in names_credential and looks_random of hooks/memory-text.awk.
_SHAPES=re.compile(r"(?<![a-z0-9])(?:(?:(?:hf|sbp|ntn|gsk|glsa)_|(?:pplx|tvly|nvapi)-|sg\.)[a-z0-9]{10}"
    r"|(?:gl(?:[a-z]{0,8}t|oas)-|hv[sbr]\.|dp\.(?:pt|st|ct|sa|scim|audit)\.)[a-z0-9_-]{10}"
    r"|(?:sk_|key-|pat[a-z0-9]{1,40}\.)[0-9a-f]{10}|pat-[a-z]{1,8}[0-9]-)|[0-9a-f]{10}-us[0-9]"
    r"|do[opr]_v1_|whsec_|shp(?:at|ca|pa|ss)_|at[ac]tt3x|lin_api_|xapp-[0-9]|dckr_[a-z]{1,8}_|sq0[a-z]{1,8}-|xkeysib-|figd_|sntry[su]_|rubygems_|pscale_[a-z]{1,8}_|pypi-age"
    r"|gocspx-|pmak-|nrak-|hrku-|bkua_|lsv2_|[0-9]{8}:aa[a-z0-9_-]{5}|(?<![a-z0-9])sk-|gh[oprsu]_|glpat-|xox[a-z]-|begin [a-z ]{0,40}private"
    r"|(?<![a-z0-9])(?:root|admin|db|database|wifi|smtp|sudo|mail) pass is \S|(?<![a-z0-9])pass is [a-z]\S{0,80}[0-9]|[/|] ?pass [a-z]\S{0,80}[0-9]"
    r"|(?<![a-z0-9])pin(?: is| ?:) ?[0-9]{4,40}(?:[^0-9.]|\.? |\.?$)|wi-?fi ?[:=] ?\S{0,80}[0-9]|[?&]sig=\S|(?<![a-z0-9])basic [a-z0-9+/]{10,150}="
    r"|(?:localhost|\.[a-z0-9-]{1,60}):[0-9]{4,5}:[a-z*][^\s:]{0,60}:[a-z*][^\s:]{0,60}:\S",re.I)
# A run of 20 letters and digits that mixes capitals, small letters and digits is a token, whoever
# made it. A commit or a checksum has no capitals, and a name such as getUserFromStore no digit.
# Two makers put a short word before 32 hex digits. A seed for one-time codes is capitals and the
# digits 2 to 7. A secret key of AWS is 40 characters, and a slash can cut it.
def _mixed(w):
    return re.search("[A-Z]",w) and re.search("[a-z]",w) and re.search("[0-9]",w)
def _random(t):
    return (any(len(w)>=20 and _mixed(w) or re.fullmatch("[A-Z2-7]{32,}|(?:[Ss][Kk]|[Dd][Aa][Pp][Ii])[0-9a-fA-F]{32,}",w) for w in re.split(r"[^A-Za-z0-9+]+",t))
        or any(len(w)==40 and _mixed(w) for w in re.split(r"[^A-Za-z0-9+/]+",t)))
# Characters that show nothing, or that turn the text around: each can split or hide a word. The
# session start hides a text with one, so the list does too.
_UNSEEN=re.compile("[\u115f\u1160\u17b4\u17b5\u180b-\u180f\u3164\uffa0\U000e0000-\U000e0fff]")
# Tools whose -p is a password (mysql -pX, docker login -p X, sshpass -p X,
# mongosh -p X), redis-cli -a X, and curl -u user:value, including combined
# short flags (-su, -sSu, -ku), -U and --proxy-user. Over-withholds the same
# flags where they mean something else (docker run -p 8080:80). Each flag may
# follow a quote, bracket, paren, = or comma (["mysql", "-pX"], cmd=--pass X),
# not only whitespace; a letter, digit or hyphen before it means mid-word.
_PW_P=("mysql","mariadb","docker","podman","sshpass","mongo")
_PFLAG=re.compile(r"(?<![A-Za-z0-9-])-p")
_AFLAG=re.compile(r"(?<![A-Za-z0-9-])-a")
_UFLAG=re.compile(r"(?<![A-Za-z0-9-])(?:-[A-Za-z]{0,8}[uU]|--user|--proxy-user)")
def _cred(t):
    if _UNSEEN.search(t) or any(unicodedata.category(c)=="Cf" for c in t):
        return True
    # What only looks like a hyphen, like a quote or like nothing at all, as the session start reads
    # it. Both are read, as a hyphen more can also end a match.
    t=unicodedata.normalize("NFKC",t).replace("—","-")
    u=re.sub("[\u034f\ufe00-\ufe0f]","",t)
    u=re.sub("[\u2010-\u2015\u2212]","-",u)
    u=re.sub("[\u2018-\u201f]",chr(34),u)
    return _holds(t) or u!=t and _holds(u)
def _holds(t):
    # Normalize first so fullwidth letters and zero-width joiners cannot split
    # a credential word: NFKC folds compatibility forms, Cf characters drop.
    t=unicodedata.normalize("NFKC",t)
    t="".join(c for c in t if unicodedata.category(c)!="Cf")
    # The same backtick and em-dash stripping the gist gets, so `DB_PASS`=x
    # and pass`word=x read as the plain names they are.
    t=t.replace("`","").replace("—","-")
    # A vendor token shape in the normalized text withholds, not just masks:
    # a zero-width or fullwidth split hides it from the gist-path mask.
    if _SECRET.search(t):
        return True
    if _CRED_I.search(t) or _CRED_CAMEL.search(t) or _SHAPES.search(t) or _random(t):
        return True
    low=t.lower()
    if any(x in low for x in _PW_P) and _PFLAG.search(t):
        return True
    if "redis-cli" in low and _AFLAG.search(t):
        return True
    if "curl" in low and _UFLAG.search(t):
        return True
    # URL userinfo (scheme://user:x@host, scheme://token@host) and scheme-less
    # user:x@host: a colon before an @ inside one whitespace-free word.
    for w in t.split():
        i=w.find(":")
        if i>=0 and w.find("@",i)>0:
            return True
    return False
# A name can label the value, so that the text needs no hint. A name that ends in one of these
# words hides any text. One that holds it as a whole part, between hyphens, dots or underscores,
# hides a text of one word only: "tests-pass-with-the-flag" is a common name.
_LABEL_END=re.compile(r"(?:keys?|pass|auth|sid)$",re.I)
_LABEL=re.compile(r"(?:^|[._-])(?:keys?|pass|auth|sid)(?:[._-]|$)",re.I)
_WITHHELD="[gist withheld: may hold a credential; bd recall {}]"
# A key that may hold a credential prints no key text at all, so the pointer
# cannot name it: the key slot stays an empty pair of backticks, which keeps
# the `key` — gist line shape (no real key is empty) for anything parsing it.
_KEY_WITHHELD="[memory withheld: key may hold a credential; run bd memories to review]"
# An agent types names into a terminal, and a line break in one would fake a section. So
# only a plain name prints, as at the session start.
_PLAIN=re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]*")
_NAME_ODD="[memory withheld: its name is not plain; run bd memories to review]"
for k,v in sorted(items.items()):
    # Strip leading @key=value metadata tokens by known key name, not any
    # @\S+ token: an unclassified @-prefixed token is body content, not
    # metadata, and must reach hazard classification below (a body that
    # legitimately starts "@always-rotate-keys-quarterly ..." must not be
    # swallowed as if it were a header field).
    # Blank space before the marks goes first, as at the session start.
    body=re.sub(r"^(@(?:type|created|salience|refs|tags)=\S+\s+)+","",v.lstrip())
    body=re.sub(r"\s+"," ",body).strip()
    # Out of date: counted in the total and not listed, as at the session start.
    if body.lower().startswith("[superseded"):
        continue
    # Classify against the pre-redaction body: the PEM fallback branch
    # above can consume to end-of-string when no END marker is present,
    # and hazard classification must not depend on whatever
    # happens to survive that redaction.
    is_haz=bool(_HAZ.search(body))
    # Redact the FULL body before any truncation happens. Redacting an
    # already-truncated excerpt lets a credential with no preceding
    # whitespace inside the visible window get cut mid-secret, with the
    # truncated prefix too short to satisfy the length requirement the
    # pattern itself imposes — printing unredacted. Redact-then-truncate
    # makes a partial secret structurally impossible: it is already
    # [REDACTED] before any cutting happens.
    # Gist text only: strip backticks and collapse em-dashes so the
    # `key` — gist line can never contain a stray backtick or em-dash
    # that makes the separator ambiguous. The key itself is untouched.
    # The strip comes first, so a backtick or em-dash inside a token
    # cannot split it out of the mask.
    body_r=body.replace("`","").replace("—","-")
    body_r=_SECRET.sub(_MASK, body_r)
    # Gist always opens at the start of the body (readable, scannable), never
    # centered on a matched phrase — a mid-string window reads as noise
    # and defeats the point of a digest. Hazard classification is conveyed
    # by bucket ordering (haz+cor+pref below) and the total=/digest=/hazard=
    # summary line, not by reshaping the excerpt.
    if len(body_r)<=80:
        excerpt=body_r
    else:
        excerpt=body_r[:80]
        if not body_r[80].isspace():
            # 80-char cut landed mid-word: trim back to the last whole word.
            cut=excerpt.rfind(" ")
            if cut>0:
                excerpt=excerpt[:cut]
        excerpt=excerpt.rstrip()+"…"
    # A body that may hold a credential prints only the pointer, never any of
    # its text. The check reads the whole memory too, marks included, as a hint
    # may stand only in a mark that was removed. It also reads the text without
    # its marks as the session start removes them: there a no-break space is part
    # of a mark, and here a mark may be empty too. Blanks are folded as in the
    # body, so a run of them cannot split a hint. Each is read after the name, as
    # the hint may stand in the name and the value in the text. Without marks the
    # texts are the same, and one read is enough. Last, the text with no backtick and no
    # invisible character: before a mark, either one keeps the mark, and alone it counts as a word.
    bare=re.sub(r"[\t-\r\x85\u2028\u2029]"," ",v)
    bare=re.sub(r"^ *(?:@(?:type|created|salience|refs|tags)=[^ ]*(?: +|$))+","",bare)
    clean="".join(c for c in v.replace("`","") if unicodedata.category(c)!="Cf")
    clean=re.sub(r"^\s*(?:@(?:type|created|salience|refs|tags)=\S*(?:\s+|$))+","",clean)
    texts={re.sub(r"\s+"," ",t).strip() for t in (body,v,bare,clean)}
    if (any(_cred(re.sub(r"\s+"," ",k+" "+t)) for t in texts) or _LABEL_END.search(k)
            or _LABEL.search(k) and any(len(re.sub("[`\u034f\ufe00-\ufe0f]","",t).split())<2 for t in texts)):
        excerpt=_WITHHELD.format(k)
    # The key prints raw, so it gets the same checks: a flagged key withholds
    # the key and the gist, even when the body itself holds no indicator.
    shown=k
    if len(k)>200 or not _PLAIN.fullmatch(k):
        shown=""
        excerpt=_NAME_ODD
    # A name that is both gets this line, as it is the more serious of the two.
    if _cred(k) or _SECRET.search(k.replace("`","").replace("—","-")):
        shown=""
        excerpt=_KEY_WITHHELD
    if is_haz:
        haz.append((shown, excerpt))
    # The kind of a memory is the start of its name, read from the real name even
    # when it is not shown.
    elif k.startswith("correction-"):
        cor.append((shown, excerpt))
    elif k.startswith("preference-"):
        pref.append((shown, excerpt))
for k,b in haz+cor+pref:
    print(f"`{k}` — {b}")
print(f"total={len(items)} digest={len(haz)+len(cor)+len(pref)} hazard={len(haz)}")
' 2>/dev/null || printf 'digest unavailable — search: bd memories <keyword>\n'
    fi
fi

echo "== handoff =="
# shellcheck disable=SC2012  # mtime-sort intended (naming isn't lexically sortable); filenames are controlled, not adversarial
newest=$(ls -t .internal/handoff/*.md 2>/dev/null | head -1)
if [ -n "$newest" ]; then
    echo "path=$newest"
    echo "head_sha=$(git rev-parse HEAD 2>/dev/null || echo none)"
    echo "doc_sha=$(grep -m1 -oE '@ *[`*]*[0-9a-f]{7,40}' "$newest" 2>/dev/null | grep -oE '[0-9a-f]{7,40}' | head -1)"
    echo "doc_mtime=$(stat -c %Y "$newest" 2>/dev/null || stat -f %m "$newest" 2>/dev/null)"
    echo "last_commit_time=$(git log -1 --format=%ct 2>/dev/null || echo none)"
    # shellcheck disable=SC2012  # count only; filenames are controlled, not adversarial
    echo "inbox_count=$(ls .internal/handoff/*.md 2>/dev/null | wc -l | tr -d ' ')"
else
    echo "none"
fi

exit 0
