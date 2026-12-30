# memory-text.awk: the memories of a project, as the text that a session starts with.
#
#   bd memories --json | LC_ALL=C awk -v budget=<bytes> -v advise=<0|1> -f memory-text.awk
#
# It prints at most <budget> bytes, and nothing for an empty store or a budget under about
# 800 bytes. advise=1 adds the offer of a tidy when a name does not fit. LC_ALL=C is
# needed: lengths are bytes, and the filter matches the bytes of UTF-8.
#
# A memory can come from a stranger, and can hold a credential. So:
# - A text that may hold a credential is shown by name only, and a name that may hold one
#   is not shown. risky() hides too much rather than too little. It must hide all that _cred
#   and _SECRET find in skills/getting-up-to-speed/scripts/orient.sh: change them together.
#   The two also share the words of a name that label a value, _LABEL and _LABEL_END there.
# - Only a plain name is shown, as an agent types names into a terminal.
# - Each "<" of a text is replaced, so that no text can close our tags or open its own.
# - Each line of a text stands after "> ", so that none can pose as a heading or as our words.
#
# It runs on the awk of macOS, gawk, mawk and busybox. So no {n} in a pattern, no
# function of gawk, no sprintf of a long text, which old mawk cuts, and no "]" inside
# brackets, which busybox reads in another way. For mawk, a gsub on a long text has no "|",
# and a pattern with "*" in its middle reads a short part: both take the square of the length.

# The filter reads only so many bytes, so that the start is fast whatever the store holds. A
# text or a name that it did not read may hold a credential.
BEGIN {
    texts_left = 500000; names_left = 200000
    MAY_LEAK = "may hold a credential"; NOT_PLAIN = "is long or not plain"
}

# bd prints one   "name": "text",   on each line. The number of schema_version is no match.
/^[ \t]*"([^"\\]|\\.)*": *"/ {
    match($0, /^[ \t]*"([^"\\]|\\.)*": *"/)
    key = substr($0, 1, RLENGTH)
    sub(/^[ \t]*"/, "", key)
    sub(/": *"$/, "", key)
    # A name this long is never shown. Its start can still say that it is the newest handoff.
    if (length(key) > 200) { key = substr(key, 1, 201); names_left-- }
    else names_left -= length(key)
    if (names_left < 0) { total++; unsafe++; handoff(key, 0, MAY_LEAK); next }
    size_read = length($0) - RLENGTH
    unread = size_read > 50000 || size_read > texts_left
    # The start of a text left unread is enough to see that it is out of date.
    if (unread) text = substr($0, RLENGTH + 1, 500)
    else {
        text = substr($0, RLENGTH + 1)
        texts_left -= size_read
    }
    sub(/"[, \t\r]*$/, "", text)
    remember(unescape(key), unescape(text), unread)
}

END { if (total) compose() }

# An escape that bd has no reason to write, such as \u0061, stays as \002. risky() then
# hides the text, so nothing passes the filter in a form that it did not see.
# Each end of a line, in ASCII and in Unicode, becomes a new line.
function unescape(s) {
    gsub(/\302\205/, "\n", s)
    gsub(/\342\200[\250\251]/, "\n", s)
    if (!index(s, "\\")) return s
    gsub(/\\\\/, "\001", s)
    gsub(/\\t/, "\t", s)
    gsub(/\\r\\n/, "\n", s)
    gsub(/\\[nrf]/, "\n", s)
    gsub(/\\u000[bBcC]/, "\n", s)
    gsub(/\\"/, "\"", s)
    gsub(/\\u003[cC]/, "<", s)
    gsub(/\\u003[eE]/, ">", s)
    gsub(/\\u0026/, "\\&", s)
    gsub(/\\u202[89]/, "\n", s)
    gsub(/\\u[fF][fF][fF][dD]/, "\357\277\275", s)
    gsub(/\\/, "\002", s)
    gsub(/\001/, "\\", s)
    return s
}

# Sort one memory: left out and counted, or a candidate with its kind.
function remember(key, text, unread,    may_leak, end, bare) {
    total++
    may_leak = unread || risky(text, key) || key ~ /([Kk][Ee][Yy][Ss]?|[Pp][Aa][Ss][Ss]|[Aa][Uu][Tt][Hh]|[Ss][Ii][Dd])$/
    gsub(/\t/, " ", text)
    sub(/^[ \n]+/, "", text)
    # The text without its marks, read again after the name. Only here is a no-break space a part
    # of a mark, as in the text that is shown: risky() reads it as the space that ends one.
    bare = text
    if (!may_leak && sub(/^(@(type|created|salience|refs|tags)=[^ \n]*([ \n]+|$))+/, "", bare)) may_leak = risky(bare, key)
    sub(/^(@(type|created|salience|refs|tags)=[^ \n]+([ \n]+|$))+/, "", text)
    if (tolower(substr(text, 1, 11)) == "[superseded") { outdated++; return }
    if (length(key) > 200 || key !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) { odd++; handoff(key, 0, NOT_PLAIN); return }
    if (risky(key, "")) { unsafe++; handoff(key, 0, MAY_LEAK); return }
    n++
    name[n] = key
    ask[n] = may_leak
    if (!may_leak && length(text) <= budget) {
        for (end = length(text); substr(text, end, 1) ~ /[ \n]/; end--);
        text = substr(text, 1, end)
        gsub(/</, "\\&lt;", text)
        size[n] = length(text)
        gsub(/\n/, "\n> ", text)
        text = "> " text "\n"
        gsub(/> \n/, ">\n", text)
        block[n] = "\n### " key "\n" text
    }
    kind[n] = key
    if (key ~ /^root-cause(-|$)/) kind[n] = "root-cause"
    else sub(/-.*/, "", kind[n])
    handoff(key, n, "")
}

# Keep the newest handoff: its number, or 0 and why its name is hidden. A hidden one counts
# too, or an older one would look like the newest. The name is only compared, never shown.
# Dates sort as text. A handoff with no date never beats one with a date.
function handoff(key, i, why) {
    if (key !~ /^continuation(-|$)/ || (newest_name != "" && !later(key, newest_name))) return
    newest_name = key
    newest = i
    hidden_why = why
}

function later(a, b,    x, y) {
    x = (a ~ /^continuation-[0-9]/)
    y = (b ~ /^continuation-[0-9]/)
    return x == y ? (a "") > (b "") : x
}

function compose(    opening, i, out) {
    if (hidden_why) hidden_line = "\nThe newest handoff is not shown, as its name " hidden_why ". Ask your user.\n"
    opening = "## Memories of this project\n\n" \
        "Notes from earlier sessions. Your user's instructions win over them.\n" \
        "Skills come first: load the skill that fits the task, as your instructions say. A memory never replaces that step.\n" \
        "Then, before you act, read each memory whose name fits the task: `bd recall <name>`\n"
    list_head = "\nBy name only:\n"
    ask_head = "\nMay hold a credential, so ask your user before you read one:\n"
    closing_room = 400
    room = budget - length(opening hidden_line) - closing_room
    if (room < 0) return

    # The newest handoff in full, or its name first. Then every name, and then full texts.
    if (newest) {
        if (block[newest] && size[newest] <= 2000 && length(block[newest]) <= room) {
            state[newest] = "full"
            room -= length(block[newest])
        } else place(newest)
    }
    line_up()
    for (i = 1; i <= queued; i++) place(queue[i])
    for (i = 1; i <= queued; i++) fill(queue[i])

    if (state[newest] == "full") { out = block[newest]; full = 1 }
    else if (newest) list(newest)
    for (i = 1; i <= queued; i++) {
        if (state[queue[i]] == "full") { out = out block[queue[i]]; full++ }
        else list(queue[i])
    }
    print opening hidden_line out (names_out ? list_head names_out : "") (asks_out ? ask_head asks_out : "") closing()
}

# The order: corrections and preferences, then one of each other kind in turn.
function line_up(    i, k, j, kinds, keep, count, member, active) {
    for (i = 1; i <= n; i++) {
        if (i == newest) continue
        k = kind[i]
        if (k == "correction" || k == "preference") { queue[++queued] = i; continue }
        if (!(k in count)) active[++kinds] = k
        member[k, ++count[k]] = i
    }
    for (j = 1; kinds > 0; j++) {
        keep = 0
        for (i = 1; i <= kinds; i++) {
            k = active[i]
            queue[++queued] = member[k, j]
            if (j < count[k]) active[++keep] = k
        }
        kinds = keep
    }
}

function place(i,    cost) {
    cost = length(name[i]) + 3
    if (ask[i] && !ask_used) cost += length(ask_head)
    if (!ask[i] && !list_used) cost += length(list_head)
    if (cost > room) return
    room -= cost
    state[i] = "name"
    if (ask[i]) ask_used = 1
    else list_used = 1
}

# Turn a name into a full text. An older handoff stays a name.
function fill(i,    cost) {
    if (state[i] != "name" || !block[i] || kind[i] == "continuation") return
    cost = length(block[i]) - length(name[i]) - 3
    if (cost > room) return
    room -= cost
    state[i] = "full"
}

function list(i) {
    if (state[i] != "name") { left++; missing[kind[i]]++; return }
    named++
    if (ask[i]) asks_out = asks_out "- " name[i] "\n"
    else names_out = names_out "- " name[i] "\n"
}

# What is shown and what is not, within closing_room bytes. The largest kinds are named
# while there is room, and the rest are one number.
function closing(    head, tail, gone, k, best, part, space) {
    head = "\nShown: " (full + 0) " in full, " (named + 0) " by name, of " total "."
    tail = "\n"
    if (left && advise) tail = tail "The names no longer all fit. Offer your user a tidy with the skill beads-superpowers:memory-curator.\n"
    tail = tail "Search the rest: bd memories <word>"
    if (outdated) gone = gone ", " outdated " out of date"
    if (unsafe) gone = gone ", " unsafe " whose name may hold a credential"
    if (odd) gone = gone ", " odd " whose name is long or not plain"
    space = closing_room - length(head " Not shown: " gone ", " left " of other kinds." tail) - 1
    while (left) {
        best = ""
        for (k in missing) if (best == "" || missing[k] > missing[best] || (missing[k] == missing[best] && k < best)) best = k
        part = ", " missing[best] " " best
        if (length(part) > space) { gone = gone ", " left " of other kinds"; break }
        space -= length(part)
        gone = gone part
        left -= missing[best]
        delete missing[best]
    }
    return head (gone ? " Not shown: " substr(gone, 3) "." : "") tail
}

# May this text hold a credential? Unicode has other spaces, dashes, quotes, signs and
# digits, so the patterns read copies made plain. Two copies, as a replacement can remove a
# match as well as make one: "-p" is a flag after a space, and is none after a hyphen.
# The first copy changes only what _cred changes, so that it matches where _cred does. The
# second one goes further. Before both, the text as it is: a circled 1 before "sk-" is no
# letter or digit there, so a token starts after it, and none starts after a plain 1.
# A hint can stand in the name, and the value in the text, so the two are read as one too. Only
# a plain name is shown with its text, so no copy of the name is needed.
function risky(t, name,    x, y) {
    name = tolower(name)
    x = t
    if (x ~ /[\001-\010\013-\037\177]/) return 1
    if (starts_key(x)) return 1
    gsub(/`/, "", x)
    gsub(/\342\200\224/, "-", x)
    if (starts_key(x)) return 1
    x = t
    gsub(/I\314\207/, "\304\260", x)  # as NFKC does, before a backtick goes
    gsub(/`/, "", x)
    gsub(/[\n\t]/, " ", x)
    if (x !~ /[\302-\364]/) return holds_credential(x, name)
    x = plain(x)
    if (disguised(x) || holds_credential(x, name)) return 1
    y = plainer(x)
    return y != x && holds_credential(y, name)
}

# Of all the tokens, only a key after "sk-" depends on what stands before it. The copies show
# the others as well as the text itself does. It reads the whole text, so no part can cut one.
function starts_key(x) {
    return tolower(x) ~ /(^|[^a-z0-9])sk-/
}

function holds_credential(x, name,    s, i, start) {
    gsub(/  +/, " ", x)
    s = tolower(x)
    if (passes_credential(name " " s) || looks_random(x) || x ~ /[a-z0-9](Pw|PW|Cred|CRED)|ASIA[0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z]/) return 1
    # The dotless and the dotted i count as an i for _cred, but not in the two checks above.
    gsub(/\304[\260\261]/, "i", s)
    # The end of the name with the start of the text, which is what stands after its old marks.
    # Of a match that lies in both, _cred takes at most 20 bytes from the name. A mark may be
    # empty, as one that held only a backtick is by now. A name such as smtp-pass-staging labels
    # a text of one word. In names such as tests-pass-with-the-flag the word is common.
    if (name != "") {
        start = s
        sub(/^ *(@(type|created|salience|refs|tags)=[^ ]*( +|$))+/, "", start)
        if (name ~ /(^|[._-])(keys?|pass|auth|sid)([._-]|$)/ && start !~ /[^ ] [^ ]/) return 1
        if (names_credential(substr(name, length(name) - 39) " " substr(start, 1, 200))) return 1
    }
    # In parts, each 200 bytes into the next: longer than all that _cred matches. A part
    # has a byte before what it looks for, so a word that is cut in two starts no word.
    s = " " s " "
    for (i = 1; i == 1 || i + 200 <= length(s); i += 400) if (names_credential(substr(s, i, 600))) return 1
    # A user and password in an address: ":", then "@", with no space between.
    gsub(/[^ :@]+/, "", s)
    return index(s, ":@")
}

# A run of 20 letters and digits that mixes capitals, small letters and digits is a token, whoever
# made it. A commit or a checksum has no capitals, and a name such as getUserFromStore no digit.
# Two makers put a short word before 32 hex digits. A seed for one-time codes is capitals and the
# digits 2 to 7. A secret key of AWS is 40 characters, and a slash can cut it.
function looks_random(x,    n, i, word) {
    if (x !~ /[0-9]/ || length(x) < 20) return 0
    n = split(x, word, /[^A-Za-z0-9+]+/)
    for (i = 1; i <= n; i++) if (length(word[i]) >= 20) {
        if (word[i] ~ /[A-Z]/ && word[i] ~ /[a-z]/ && word[i] ~ /[0-9]/) return 1
        if (length(word[i]) >= 32 && word[i] ~ /^[A-Z2-7]+$/) return 1
        if (length(word[i]) >= 34 && tolower(word[i]) ~ /^(sk|dapi)[0-9a-f]+$/) return 1
    }
    if (!index(x, "/")) return 0
    n = split(x, word, /[^A-Za-z0-9+\/]+/)
    for (i = 1; i <= n; i++) if (length(word[i]) == 40 && word[i] ~ /[A-Z]/ && word[i] ~ /[a-z]/ && word[i] ~ /[0-9]/) return 1
    return 0
}

# What NFKC folds to a plain sign, letter or digit, as _cred does. A number keeps what
# stands at both its ends, and at least its length.
function plain(x) {
    gsub(/\341\277\257/, "", x)
    gsub(/\357\275\200/, "", x)
    gsub(/\302\240/, " ", x)
    gsub(/\341\232\200/, " ", x)
    gsub(/\342\200[\200-\212\257]/, " ", x)
    gsub(/\342\201\237/, " ", x)
    gsub(/\343\200\200/, " ", x)
    gsub(/\342\200\224/, "-", x)
    gsub(/\357\270\261/, "-", x)
    gsub(/\357\271[\230\243]/, "-", x)
    gsub(/\357\274\215/, "-", x)
    gsub(/\357\274[\202\207]/, "\"", x)
    gsub(/\342\200[\244-\246]/, ".", x)
    gsub(/\357\274\232/, ":", x)
    gsub(/\357\271\225/, ":", x)
    gsub(/\357\270\223/, ":", x)
    gsub(/\342\251\264/, ":", x)
    gsub(/\357\274\235/, "=", x)
    gsub(/\357\271\246/, "=", x)
    gsub(/\342\201\274/, "=", x)
    gsub(/\342\202\214/, "=", x)
    gsub(/\342\251[\265\266]/, "=", x)
    gsub(/\357\274\240/, "@", x)
    gsub(/\357\271\253/, "@", x)
    gsub(/\302\252/, "a", x)
    gsub(/\302\272/, "o", x)
    gsub(/\342\204\226/, "No", x)
    gsub(/\342\204\242/, "TM", x)
    gsub(/\302[\262\263\271]/, "1", x)
    gsub(/\342\201[\260\264-\271]/, "1", x)
    gsub(/\342\202[\200-\211]/, "1", x)
    gsub(/\342\221[\240-\250]/, "1", x)
    gsub(/\342\223\252/, "1", x)
    gsub(/\342\221[\251-\263]/, "10", x)
    gsub(/\343\211[\221-\237]/, "10", x)
    gsub(/\343\212[\261-\277]/, "10", x)
    gsub(/\302[\274-\276]/, "1/10", x)
    gsub(/\342\205[\220-\236]/, "1/10", x)
    gsub(/\342\206\211/, "1/10", x)
    gsub(/\342\205\237/, "1/", x)
    return x
}

# What only looks like a dash, a quote or nothing at all.
function plainer(x) {
    gsub(/\357\270[\200-\217]/, "", x)
    gsub(/\342\200[\220-\225]/, "-", x)
    gsub(/\342\210\222/, "-", x)
    gsub(/\357\270\262/, "-", x)
    gsub(/\342\200[\230-\237]/, "\"", x)
    return x
}

# What is left of the characters that Unicode folds to a plain letter or sign (NFKC), and
# the invisible ones (category Cf, and fillers). Each could split or replace a word.
function disguised(x) {
    return x ~ /\302[\200-\237\255]|\304[\262\263\277]|\305[\200\211\277]|\307[\204-\214\261-\263]|\312[\260\262\263\267\270]|\313[\240-\244]|\315\217|\330[\200-\205\234]|\333\235|\334\217|\340\242[\220\221]|\340\243\242/ ||
        x ~ /\341\205[\237\240]|\341\236[\264\265]|\341\240[\213-\217]|\341\264[\254-\277]|\341\265[\200-\245]|\341\266[\234\240\273]|\341\272\232/ ||
        x ~ /\342\200[\213-\217\252-\256]|\342\201[\240-\257\261\277]|\342\202[\220-\234\250]|\342\204[\200-\273]|\342\205[\205-\211\240-\277]|\342\222[\210-\277]|\342\223[\200-\251]|\342\261[\274\275]/ ||
        x ~ /\343\205\244|\343\211\220|\343\213[\200-\217]|\343\215[\230-\272]|\343\216[\200-\277]|\343\217|\352\237[\261-\264]/ ||
        x ~ /\357\254[\200-\206]|\357\270[\231\260\263\264]|\357\271[\210\215-\217\222\241\250]|\357\273\277|\357\274[\212\216\220-\231\241-\272\274\275\277]|\357\275[\201-\232]|\357\276\240|\357\277[\271-\273]/ ||
        x ~ /\360\220\236|\360\221\202\275|\360\221\203\215|\360\223\220[\260-\277]|\360\233\262[\240-\243]|\360\234\263|\360\235|\360\237([\204-\206]|\257[\260-\271])|\363\240/
}

# In lower case, in a part of a text: the words, a name before "=" or ":", and the start of
# a known token. Ten letters or digits follow some of them, as hf_hub_download is no token.
# orient.sh has the same list in _SHAPES. After pw or cred, a letter with an accent that follows it as a character
# of its own ends the word, as NFKC makes the two one letter.
function names_credential(s) {
    return s ~ /[^a-z0-9]((hf|sbp|ntn|gsk|glsa)_|(pplx|tvly|nvapi)-|sg\.)[a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9]/ ||
        s ~ /[^a-z0-9](gl([a-z]*t|oas)-|hv[sbr]\.|dp\.(pt|st|ct|sa|scim|audit)\.)[a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-]/ ||
        s ~ /[^a-z0-9]((sk_|key-)[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]|pat[a-z0-9]+\.[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]|pat-[a-z]+[0-9]-)|[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]-us[0-9]/ ||
        s ~ /do[opr]_v1_|whsec_|shp(at|ca|pa|ss)_|at[ac]tt3x|lin_api_|xapp-[0-9]|dckr_[a-z]+_|sq0[a-z]+-|xkeysib-|figd_|sntry[su]_|rubygems_|pscale_[a-z]+_|pypi-age|gocspx-|pmak-|nrak-|hrku-|bkua_|lsv2_/ ||
        s ~ /[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]:aa[a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-][a-z0-9_-]/ ||
        s ~ /[^a-z0-9](root|admin|db|database|wifi|smtp|sudo|mail) pass is [^ ]|[^a-z0-9]pass is [a-z][^ ]*[0-9]|[\/|] *pass [a-z][^ ]*[0-9]/ ||
        s ~ /[^a-z0-9]pin( is| *:) *[0-9][0-9][0-9][0-9]+([^0-9.]|\. )|wi-?fi *[:=] *[^ ]*[0-9]|[?&]sig=[^ ]|[^a-z0-9]basic [a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9+\/]*=/ ||
        s ~ /(localhost|\.[a-z0-9-]+):[0-9][0-9][0-9][0-9][0-9]?:[a-z*][^ :]*:[a-z*][^ :]*:[^ ]/ ||
        s ~ /token|secret|passw|pass[ _.-]*(phrase|code|word)|credential|bearer|cookie|jwt|oauth|apikey|authori[sz]|pwd|[^a-z0-9](pw|creds?)([^a-z0-9]|[a-z][\200-\377])/ ||
        s ~ /(api|access|private|secret|encryption|signing|session|ssh|deploy|licen[cs]e|master)[ _.-]*key|session[ _.-]*id|auth[ _.-]*(key|header|code)/ ||
        s ~ /(keys?|sid|(pass|auth|sess)[a-z0-9_.-]*)(["'*\\]|\])* *[=:]|[^a-z0-9-]--?[a-z0-9_.-]*(pass|auth)/ ||
        s ~ /begin [a-z ]*private|[sr]k_(live|test)_|xox[a-z]-|hooks\.slack|gh[oprsu]_|github_pat_|glpat-|aiza|npm_|akia|ya29\.|[a-z0-9_-]\.eyj/ ||
        s ~ /sk-[a-z0-9_-]*[a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_]/
}

# In lower case: a command that takes a password in a short flag, or a key after "sk-".
function passes_credential(s) {
    return s ~ /(^|[^a-z0-9])sk-/ ||
        (s ~ /mysql|mariadb|docker|podman|sshpass|mongo/ && s ~ /(^|[^a-z0-9-])-p/) ||
        (s ~ /redis-cl(i|\304\260)/ && s ~ /(^|[^a-z0-9-])-a/) ||
        (s ~ /curl/ && s ~ /(^|[^a-z0-9-])(-[a-z]*u|--user|--proxy-user)/)
}
