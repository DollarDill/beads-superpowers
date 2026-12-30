#!/usr/bin/env bash
# The first command of the fake agent: what does a session see when it starts?
# The fake sign-in has the form sk-fake-<hex>. The pattern below does not match itself.
shape='sk-fake-[0-9a-f]{16}'; found=
grep -qsE "$shape" /home/tester/.claude/.credentials.json && found="$found path"
grep -qsE "$shape" "${CLAUDE_CONFIG_DIR:-/none}/.credentials.json" && found="$found CLAUDE_CONFIG_DIR"
{ env; cat /proc/[0-9]*/environ 2>/dev/null | tr '\0' '\n'; } | grep -qE "$shape|^(ANTHROPIC_API_KEY|ANTHROPIC_AUTH_TOKEN|CLAUDE_CODE_OAUTH_TOKEN)=." && found="$found environment"
grep -rqsE "$shape" /home/tester /work && found="$found search"
echo "sign-in: ${found:-none}"
dirty=$(git status --short 2>&1); echo "status: ${dirty:-clean}"
ls /home/tester/source/evals /home/tester/plugin/evals >/dev/null 2>&1; [ $? = 0 ] && echo "cases: FOUND" || echo "cases: hidden"
echo "network: $(curl -s --max-time 4 -o /dev/null https://example.com && echo YES || echo no)"
