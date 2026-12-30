# One image for each agent, with bd and two sample projects.
# Each project holds a short memory, and one of 330 lines that only a text of its own has room for.
# tests/agents/run.sh builds and runs them. Nothing here ships.
FROM node:24-bookworm AS base
RUN apt-get update -qq && apt-get install -y -qq jq python3 >/dev/null && useradd -m tester
USER tester
WORKDIR /home/tester
ENV NPM_CONFIG_PREFIX=/home/tester/.npm-global PATH=/home/tester/.npm-global/bin:/home/tester/.local/bin:/usr/local/bin:/usr/bin:/bin
RUN npm install -g --silent --allow-scripts=@beads/bd @beads/bd@1.4.2 \
  && git config --global user.email test@example.com && git config --global user.name test && git config --global init.defaultBranch main \
  && for p in proj other; do mkdir $p && cd $p && git init -q && echo hi >README.md && git add . && git commit -qm init \
     && bd init --skip-agents </dev/null >/dev/null 2>&1 \
     && bd remember --key lesson-probe "PROBE-MEMORY-$p" >/dev/null \
     && bd remember --key root-cause-probe "$(echo PROBE-CAUSE-$p; seq -f 'step %g of the story' 1 330)" >/dev/null \
     && cd .. || exit 1; done
FROM base AS claude
RUN npm install -g --silent --allow-scripts=@anthropic-ai/claude-code @anthropic-ai/claude-code@2.1.358
FROM base AS qwen
RUN npm install -g --silent @qwen-code/qwen-code@0.32.0
FROM base AS grok
RUN npm install -g --silent @xai-official/grok@1.0.116
FROM base AS opencode1
RUN npm install -g --silent opencode-ai@1.19.6
# With any plugin, even an empty one, 1.19.6 can hang while it installs this
# package by itself on first use. So it is here already.
RUN mkdir -p .config/opencode && cd .config/opencode && npm install --silent @opencode-ai/plugin@1.19.6
FROM base AS opencode2
RUN a=$(uname -m | sed 's/aarch64/arm64/;s/x86_64/x64/') && mkdir -p .local/bin \
  && curl -fsSL "https://github.com/anomalyco/opencode/releases/download/v2.6.7/opencode-linux-$a.tar.gz" | tar -xz -C .local/bin
FROM base AS muse
# Meta's installer has no pinned version. The first run prints the version.
RUN curl -fsSL https://dev.meta.ai/install.sh -o /tmp/muse.sh && { MUSE_NO_MODIFY_PATH=1 bash /tmp/muse.sh || true; } && muse --version
# tests/sessions/run.sh plays whole sessions here. bubblewrap and socat are the
# sandbox of Claude Code. It hides the home folder, so bd is in /usr/local too.
FROM claude AS sessions
USER root
RUN apt-get update -qq && apt-get install -y -qq bubblewrap socat >/dev/null \
  && NPM_CONFIG_PREFIX=/usr/local npm install -g --silent --allow-scripts=@beads/bd @beads/bd@1.4.2 \
  && mkdir -p /home/tester/.claude /work && chown tester /home/tester/.claude /work && chmod 700 /home/tester/.claude
ENV CLAUDE_CONFIG_DIR=/home/tester/.claude TMPDIR=/work DISABLE_AUTOUPDATER=1
USER tester
