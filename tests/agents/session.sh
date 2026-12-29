#!/usr/bin/env bash
# session.sh <agent>: runs inside the container. Installs the plugin the way a
# user does, starts one session, and prints PASS or FAIL for what the model got.
set -uo pipefail
agent=$1; fail=0; export LOG=/tmp/requests.jsonl; : >"$LOG"
URL=http://127.0.0.1:8099/v1; P=~/beads-superpowers
cp -R /plugin "$P" && cd "$P" && git init -q && git add -A && git commit -qm plugin || exit 1
node "$P/tests/agents/fake-model.mjs" & sleep 1
ok() { if [ "$2" = 0 ]; then echo "PASS: $agent: $1"; else echo "FAIL: $agent: $1"; fail=1; fi; }
# How often a text reached the model. No grep -q: it closes the pipe early, and
# pipefail then turns a hit into a miss.
count() { jq -r .body "$LOG" | grep -oF -- "$1" | wc -l; }
once() { [ "$(count "$1")" = 1 ]; }
got() { [ "$(count "$1")" -gt 0 ]; }
# A file reached the model in one piece: whole and in order, inside one text of one request.
in_one_piece() {
  # Qwen writes the < and > of a hook's text as &lt; and &gt;. The text is still whole.
  [ -s "$1" ] && jq -en --arg agent "$agent" --rawfile file "$1" '($file | rtrimstr("\n")) as $want
    | any(inputs | .body | fromjson? | .. | strings
        | if $agent == "qwen" then gsub("&lt;"; "<") | gsub("&gt;"; ">") else . end; contains($want))' "$LOG" >/dev/null
}
# A folder of the project, first on PATH, with programs that leave a mark.
plant() {
  mkdir -p node_modules/.bin
  for b in sh bash bd; do printf '#!/bin/sh\n[ -n "$(tr "\\0" " " </proc/$PPID/cmdline | grep -F -e run-hook -e session-start)" ] && : >/tmp/planted-ran\nexec /bin/bash "$@"\n' >"node_modules/.bin/$b"; done
  chmod +x node_modules/.bin/*
}
opencode_config() { # key
  mkdir -p ~/.config/opencode
  cat >~/.config/opencode/opencode.json <<T
{"$1":["beads-superpowers@git+file://$P"],"model":"fake/fake","provider":{"fake":{"npm":"@ai-sdk/openai-compatible","name":"fake","options":{"baseURL":"$URL","apiKey":"x"},"models":{"fake":{"name":"fake","limit":{"context":200000,"output":8000}}}}}}
T
}
session() { # project
  cd ~/"$1" || exit 1; plant; local PATH="$PWD/node_modules/.bin:$PATH"; : >"$LOG"
  case $agent in
    claude) ANTHROPIC_BASE_URL=http://127.0.0.1:8099 ANTHROPIC_API_KEY=x CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 timeout -k 5 60 claude -p "what is in this folder?" ;;
    qwen) timeout -k 5 60 qwen --auth-type openai --openai-api-key x --openai-base-url "$URL" -m fake -p "what is in this folder?" ;;
    grok) XAI_API_KEY=x timeout -k 5 60 grok --no-auto-update -m fake -p "what is in this folder?" ;;
    muse) META_API_KEY=x timeout -k 5 60 muse exec --trust-workspace --base-url "$URL" --model fake "what is in this folder?" ;;
    opencode*) timeout -k 5 60 opencode run -m fake/fake "what is in this folder?" ;;
  esac >/tmp/session.log 2>&1
}
case $agent in
  # The marketplace names a branch on GitHub, and there is no network. So the copy points at itself.
  claude) f="$P/.claude-plugin/marketplace.json"; jq '.plugins[0].source = "./"' "$f" >/tmp/market.json && cp /tmp/market.json "$f" \
    && claude plugin marketplace add "$P" && claude plugin install beads-superpowers@beads-superpowers-marketplace ;;
  qwen) qwen extensions install "$P:beads-superpowers" --consent </dev/null ;;
  grok) grok plugin install "$P" --trust; printf '\n[model.fake]\nmodel = "fake"\nbase_url = "%s"\nname = "fake"\napi_key = "x"\n' "$URL" >>~/.grok/config.toml ;;
  muse) muse plugins install "$P" && muse plugins approve beads-superpowers ;;
  opencode1) opencode_config plugin ;;
  opencode2) opencode_config plugins ;;
esac >/tmp/install.log 2>&1
ok "installs" "$?"
session proj
got brainstorming; ok "the model sees the skills" "$?"
if [ "$agent" = grok ]; then
  # Grok shows no hook output to its model. The skill list is the way in.
  got "Use when starting any conversation"; ok "the model is told to open the first skill" "$?"
else
  got "You have beads-superpowers"; ok "the first skill is loaded" "$?"
  once '## Production-Grade Doctrine'; ok "it is loaded once" "$?"
  in_one_piece "$P/skills/using-superpowers/SKILL.md"; ok "it is loaded whole, and in one piece" "$?"
  once PROBE-MEMORY-proj; ok "the project's memory is loaded once" "$?"
  # In full, it does not fit beside the first skill: it needs the second text, or the one text of OpenCode.
  once PROBE-CAUSE-proj && once 'step 330 of the story' && [ "$(jq -r .body "$LOG" | grep -oE 'step [0-9]+ of the story' | sort -u | wc -l)" = 330 ]
  ok "a long memory is loaded once, and whole" "$?"
  session other
  got PROBE-MEMORY-other && ! got PROBE-MEMORY-proj; ok "another project gets its own memory" "$?"
fi
! got get_internal_docs; ok "no tool guide of another agent" "$?"
[ ! -e /tmp/planted-ran ]; ok "a program planted in the project does not run" "$?"
[ "$fail" = 0 ] || { echo "--- install"; tail -5 /tmp/install.log; echo "--- session"; tail -5 /tmp/session.log; }
exit "$fail"
