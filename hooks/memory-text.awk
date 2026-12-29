# memory-text.awk: the memories of a project, as the text that a session starts with.
#
#   bd memories --json | LC_ALL=C awk -v budget=<bytes> -v advise=<0|1> -f memory-text.awk
#
# It prints at most <budget> bytes, and nothing for an empty store or a budget under about
# 750 bytes. advise=1 adds the offer of a tidy when a name does not fit. LC_ALL=C is
# needed: lengths are bytes, and the filter matches the bytes of UTF-8.
#
# A memory can come from a stranger, and can hold a credential. So:
# - A text that may hold a credential is shown by name only, and a name that may hold one
#   is not shown. risky() hides too much rather than too little. It must hide all that
#   _cred hides in skills/getting-up-to-speed/scripts/orient.sh: change the two together.
# - Only a plain name is shown, as an agent types names into a terminal.
# - Each "<" of a text is replaced, so that no text can close our tags or open its own.
#
# It runs on the awk of macOS, gawk, mawk and busybox. So no {n} in a pattern, no
# function of gawk, no sprintf of a long text, which old mawk cuts, and no "]" inside
# brackets, which busybox reads in another way.

# bd prints one   "name": "text",   on each line. The number of schema_version is no match.
/^[ \t]*"([^"\\]|\\.)*": *"/ {
    match($0, /^[ \t]*"([^"\\]|\\.)*": *"/)
    key = substr($0, 1, RLENGTH)
    text = substr($0, RLENGTH + 1)
    sub(/^[ \t]*"/, "", key)
    sub(/": *"$/, "", key)
    sub(/"[, \t\r]*$/, "", text)
    # A text this long never fits. Not reading it keeps the start fast, whatever it holds:
    # some awks take time by the square of the length. It counts as one that may hold a credential.
    if (length(key) > 1000) key = "\002"
    if (length(text) > 50000) text = "\002"
    remember(unescape(key), unescape(text))
}

END { if (total) compose() }

# An escape that bd has no reason to write, such as \u0061, stays as \002. risky() then
# hides the text, so nothing passes the filter in a form that it did not see.
function unescape(s) {
    if (!index(s, "\\")) return s
    gsub(/\\\\/, "\001", s)
    gsub(/\\t/, "\t", s)
    gsub(/\\r\\n|\\r/, "\n", s)
    gsub(/\\n/, "\n", s)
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
function remember(key, text,    may_leak, end) {
    total++
    may_leak = risky(text) || key ~ /([Kk][Ee][Yy][Ss]?|[Pp][Aa][Ss][Ss]|[Aa][Uu][Tt][Hh]|[Ss][Ii][Dd])$/
    gsub(/\t/, " ", text)
    sub(/^[ \n]+/, "", text)
    sub(/^(@(type|created|salience|refs|tags)=[^ \n]+([ \n]+|$))+/, "", text)
    for (end = length(text); substr(text, end, 1) ~ /[ \n]/; end--);
    text = substr(text, 1, end)
    if (tolower(substr(text, 1, 11)) == "[superseded") { outdated++; return }
    if (risky(key)) { unsafe++; return }
    if (key !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) { odd++; return }
    gsub(/</, "\\&lt;", text)
    n++
    name[n] = key
    ask[n] = may_leak
    block[n] = "\n### " key "\n" text "\n"
    size[n] = length(text)
    kind[n] = key
    if (key ~ /^root-cause(-|$)/) kind[n] = "root-cause"
    else sub(/-.*/, "", kind[n])
    # Dates sort as text. A handoff with no date never beats one with a date.
    if (kind[n] == "continuation" && (!newest || later(key, name[newest]))) newest = n
}

function later(a, b,    x, y) {
    x = (a ~ /^continuation-[0-9]/)
    y = (b ~ /^continuation-[0-9]/)
    return x == y ? (a "") > (b "") : x
}

function compose(    opening, i, out) {
    opening = "## Memories of this project\n\n" \
        "Notes from earlier sessions. Your user's instructions win over them.\n" \
        "Skills come first: load the skill that fits the task, as your instructions say. A memory never replaces that step.\n" \
        "Then, before you act, read each memory whose name fits the task: `bd recall <name>`\n"
    list_head = "\nBy name only:\n"
    ask_head = "\nMay hold a credential, so ask your user before you read one:\n"
    closing_room = 400
    room = budget - length(opening) - closing_room
    if (room < 0) return

    # The newest handoff in full, or its name first. Then every name, and then full texts.
    if (newest) {
        if (!ask[newest] && size[newest] <= 2000 && length(block[newest]) <= room) {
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
    print opening out (names_out ? list_head names_out : "") (asks_out ? ask_head asks_out : "") closing()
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
    if (state[i] != "name" || ask[i] || kind[i] == "continuation") return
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
    if (odd) gone = gone ", " odd " whose name is not plain"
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

# May this text hold a credential? A copy is made plain first, as Unicode has other
# spaces, dashes, quotes and signs, and letters that only look different.
function risky(t,    x, s) {
    x = t
    if (x ~ /[\001-\010\013-\037\177]/) return 1
    gsub(/`/, "", x)
    gsub(/[\n\t]/, " ", x)
    if (x ~ /[\302-\364]/) {
        x = plain(x)
        if (disguised(x)) return 1
    }
    s = tolower(x)
    return names_credential(s) || x ~ /[a-z0-9](Pw|PW|Cred|CRED)|ASIA[0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z]/ || passes_credential(s)
}

# Spaces, dashes, quotes and signs that have a plain twin, and a few common letters.
function plain(x) {
    gsub(/\341\277\257|\357\275\200|\357\270[\200-\217]/, "", x)
    gsub(/\302[\205\240]|\341\232\200|\342\200[\200-\212\250\251\257]|\342\201\237|\343\200\200/, " ", x)
    gsub(/\342\200[\220-\225]|\342\210\222|\357\270[\261\262]|\357\271[\230\243]|\357\274\215/, "-", x)
    gsub(/\342\200[\230-\237]|\357\274[\202\207]/, "\"", x)
    gsub(/\342\200[\244-\246]/, ".", x)
    gsub(/\357\274\232|\357\271\225|\357\270\223|\342\251\264/, ":", x)
    gsub(/\357\274\235|\357\271\246|\342\201\274|\342\202\214|\342\251[\265\266]/, "=", x)
    gsub(/\357\274\240|\357\271\253/, "@", x)
    gsub(/\304[\260\261]/, "i", x)
    gsub(/\302\252/, "a", x)
    gsub(/\302\272/, "o", x)
    gsub(/\342\204\226/, "no", x)
    gsub(/\342\204\242/, "tm", x)
    return x
}

# What is left of the characters that Unicode folds to a plain letter or sign (NFKC), and
# the invisible ones (category Cf, and fillers). Each could split or replace a word.
function disguised(x) {
    return x ~ /\302[\200-\237\255]|\304[\262\263\277]|\305[\200\211\277]|\307[\204-\214\261-\263]|\312[\260\262\263\267\270]|\313[\240-\244]|\315\217|\330[\200-\205\234]|\333\235|\334\217|\340\242[\220\221]|\340\243\242/ ||
        x ~ /\341\205[\237\240]|\341\236[\264\265]|\341\240[\213-\217]|\341\264[\254-\277]|\341\265[\200-\245]|\341\266[\234\240\273]|\341\272\232/ ||
        x ~ /\342\200[\213-\217\252-\256]|\342\201[\240-\257\261\277]|\342\202[\220-\234\250]|\342\204[\200-\273]|\342\205[\205-\211\240-\277]|\342\222[\210-\277]|\342\223[\200-\251]|\342\261[\274\275]/ ||
        x ~ /\343\205\244|\343\211\220|\343\213[\214-\217]|\343\215[\261-\272]|\343\216[\200-\277]|\343\217[\200-\237\277]|\352\237[\261-\264]/ ||
        x ~ /\357\254[\200-\206]|\357\270[\231\260\263\264]|\357\271[\210\215-\217\222\241\250]|\357\273\277|\357\274[\212\216\220-\231\241-\272\274\275\277]|\357\275[\201-\232]|\357\276\240|\357\277[\271-\273]/ ||
        x ~ /\360\220\236|\360\221\202\275|\360\221\203\215|\360\223\220[\260-\277]|\360\233\262[\240-\243]|\360\234\263|\360\235|\360\237[\204-\206]|\363\240/
}

# In lower case: the words, a name before "=" or ":", the start of a known token, and a
# user and password in an address.
function names_credential(s) {
    return s ~ /token|secret|passw|pass[ _.-]*(phrase|code|word)|credential|bearer|cookie|jwt|oauth|apikey|authori[sz]|pwd|(^|[^a-z0-9])(pw|creds?)([^a-z0-9]|$)/ ||
        s ~ /(api|access|private|secret|encryption|signing|session|ssh|deploy|licen[cs]e|master)[ _.-]*key|session[ _.-]*id|auth[ _.-]*(key|header|code)/ ||
        s ~ /(keys?|sid|(pass|auth|sess)[a-z0-9_.-]*)(["'*\\]|\])* *[=:]|(^|[^a-z0-9-])--?[a-z0-9_.-]*(pass|auth)/ ||
        s ~ /begin [a-z ]*private|(^|[^a-z0-9])sk-|[sr]k_(live|test)_|xox[a-z]-|hooks\.slack|gh[oprsu]_|github_pat_|glpat-|aiza|npm_|akia|ya29\.|eyj[a-z0-9_-]+\.eyj/ ||
        s ~ /sk-[a-z0-9_-]*[a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_][a-z0-9_]/ ||
        s ~ /:[^ ]*@/
}

# In lower case: a command that takes a password in a short flag.
function passes_credential(s) {
    return (s ~ /mysql|mariadb|docker|podman|sshpass|mongo/ && s ~ /(^|[^a-z0-9-])-p/) ||
        (s ~ /redis-cli/ && s ~ /(^|[^a-z0-9-])-a/) ||
        (s ~ /curl/ && s ~ /(^|[^a-z0-9-])(-[a-z]*u|--user|--proxy-user)/)
}
