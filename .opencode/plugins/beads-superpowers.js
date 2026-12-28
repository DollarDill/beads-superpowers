/**
 * beads-superpowers plugin for OpenCode.ai
 *
 * Upstream-parity base: obra/superpowers .opencode/plugins/superpowers.js (v6.1.1)
 * — bootstrap injected via message transform into the first user message
 * (upstream #750/#894), module-level caching (#1202), skills auto-registered via
 * the config hook. Install is the git-backed package spec in opencode.json
 * (see ../INSTALL.md); everything resolves repo-relative — no fallback roots.
 *
 * Fork delta (minimal, policy-free): bootstrap content comes from the canonical
 * composer `hooks/session-start --emit-plain` (using-superpowers bootstrap +
 * composed <beads-context>); on failure it falls back to a minimal pointer —
 * NEVER the full bd prime dump. Plus a compaction re-injection hook. All
 * selection/degradation policy lives in hooks/session-start; the anti-fork
 * guard is tests/hooks/test-opencode-injection.mjs.
 *
 * OpenCode 2 loads the default export { id, setup } instead (upstream v7.1.0).
 * It runs as a long-lived service that can hold many projects, so its half
 * composes for each session, in that session's own project folder, and never
 * in the folder where the service started. Tests: test-opencode-v2.mjs.
 */

import path from 'path';
import { execSync } from 'child_process';
import { existsSync, readdirSync, readFileSync, realpathSync, statSync } from 'fs';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

const packageRoot = path.resolve(__dirname, '../..');
const skillsDir = path.join(packageRoot, 'skills');

// Module-level cache for bootstrap content (upstream #1202 pattern).
// undefined = not yet loaded; a string = cached payload (composed or pointer).
let _bootstrapCache = undefined;

// What each injected text starts with. The guard looks only at the start of a
// part: a prompt may mention the tag (upstream #2197).
const OPENINGS = [
  '<EXTREMELY_IMPORTANT>\nYou have beads-superpowers.',
  '<EXTREMELY_IMPORTANT>\nbeads-superpowers: session composer unavailable',
];
const isBootstrap = (part, bootstrap) => part.type === 'text' && typeof part.text === 'string'
  && (part.text === bootstrap || OPENINGS.some(o => part.text.startsWith(o)));

// A helper's session has a parentID. It gets no bootstrap: the text tells the
// lead agent to design and to ask for approval, and a helper would start that
// again (upstream #2160). Skills stay available to it. A failed lookup counts
// as a lead session and is not remembered, so the next request asks again.
const _childSessions = new Map();
const remember = (map, key, value) => {
  // The service lives for weeks: drop the oldest entry when the map is full.
  if (map.size >= 512) map.delete(map.keys().next().value);
  map.set(key, value);
};
const isChildSession = async (lookup, id) => {
  if (!id || !lookup) return false;
  if (_childSessions.has(id)) return _childSessions.get(id);
  try {
    const res = await lookup(id);
    const session = res && typeof res === 'object' && 'data' in res ? res.data : res;
    if (session?.id !== id) throw new Error('no session record');
    const child = typeof session.parentID === 'string' && session.parentID !== '';
    remember(_childSessions, id, child);
    return child;
  } catch (err) {
    console.error('[beads-superpowers] session lookup failed, treating it as a lead session:', err);
    return false;
  }
};

// Starts the composer for one project. projectDir: the session's project
// (OpenCode 2). Without it, the process's own folder is the project (OpenCode 1).
const createComposer = (projectDir) => {

  // hooks/session-start's in-project PATH-entry drop, for this process. The
  // rule is hooks/run-hook-unix.sh's bsp_outside, applied to <entry>/bash: an
  // entry is dropped when it has a . or .. component, passes through the cwd
  // as written, or lies physically inside the cwd tree or the project root
  // (CLAUDE_PROJECT_DIR, else CURSOR_PROJECT_DIR, else the highest .git
  // ancestor of the cwd), all compared by file identity; every entry is
  // dropped when a root variable is relative or does not resolve. Pinned
  // with the shell copies by tests/hooks/test-path-containment.sh.
  const entryOutside = () => {
    const strip1 = (p) => (p.endsWith('/') ? p.slice(0, -1) : p);
    // Shell `cd -P <p>/ && pwd -P`: the physical directory, or ''. The
    // native realpath(3) lets the kernel resolve a symlink before a later
    // "..", as the shell copies do; realpathSync's JS version cancels
    // lnk/.. as text first and lands elsewhere.
    const physDir = (p) => {
      try {
        return statSync(p).isDirectory() ? realpathSync.native(p) : '';
      } catch {
        return '';
      }
    };
    // p or an ancestor of it, up to /, is the same directory as d: compared
    // by identity (device and inode), never by spelling, since a case- or
    // normalisation-insensitive filesystem (the macOS APFS default) gives one
    // directory many spellings. The launcher's bsp_within.
    const same = (a, b) => {
      try {
        const x = statSync(a, { bigint: true });
        const y = statSync(b, { bigint: true });
        return x.dev === y.dev && x.ino === y.ino;
      } catch {
        return false;
      }
    };
    const within = (p, d) => {
      for (;;) {
        if (same(p, d)) return true;
        if (!/\/.*[^/]/.test(p)) return false;
        p = p.slice(0, p.lastIndexOf('/')) || '/';
      }
    };
    let cwd = '';
    try { cwd = projectDir ? physDir(projectDir) : process.cwd(); } catch { cwd = ''; }
    let ok = true;
    let root = '';
    // With a projectDir, the root variables describe the folder where the
    // service started, so they say nothing about this session.
    for (const v of projectDir ? [] : ['CLAUDE_PROJECT_DIR', 'CURSOR_PROJECT_DIR']) {
      const val = process.env[v] ?? '';
      if (val.startsWith('/')) root = root || val;
      else if (val) ok = false;
    }
    if (root) {
      root = physDir(root);
      if (!root) ok = false;
    } else if (ok) {
      root = cwd;
      let d = cwd;
      while (d) {
        if (existsSync(strip1(d) + '/.git')) root = d;
        if (d === '/') break;
        d = d.slice(0, d.lastIndexOf('/')) || '/';
      }
    }
    return (entry) => {
      const cand = strip1(entry) + '/bash';
      if (cand.includes('/./') || cand.includes('/../')) return false;
      const dir = cand.slice(0, cand.lastIndexOf('/'));
      if (within(dir, projectDir || '.')) return false;
      const d = physDir(dir + '/');
      if (!(ok && cwd && root && d)) return false;
      return !(within(d, projectDir || '.') || within(d, root));
    };
  };

  // The env for every child: PATH cut to absolute entries outside the
  // project, with hooks/session-start's rule (~ and ~/x become $HOME when
  // HOME is absolute, anything else relative is dropped, then every entry
  // inside the project, see entryOutside; fallback /usr/bin:/bin). An empty
  // or relative entry, or PATH="", makes a lookup search the cwd, an
  // untrusted project, and an absolute entry can sit inside it
  // (<proj>/node_modules/.bin); the launcher's bash and `bd` are both
  // looked up on it.
  const childEnv = () => {
    const home = process.env.HOME ?? '';
    const outside = entryOutside();
    const keep = [];
    for (let p of (process.env.PATH ?? '').split(':')) {
      if (p === '~' || p.startsWith('~/')) {
        if (!home.startsWith('/')) continue;
        p = home + p.slice(1);
      } else if (!p.startsWith('/')) {
        continue;
      }
      if (outside(p)) keep.push(p);
    }
    const env = { ...process.env, PATH: keep.join(':') || '/usr/bin:/bin' };
    if (projectDir) {
      delete env.CLAUDE_PROJECT_DIR;
      delete env.CURSOR_PROJECT_DIR;
    }
    return env;
  };
  const inProject = projectDir ? { cwd: projectDir } : {};

  // On Windows the plugin starts no child: CreateProcess and cmd.exe
  // (execSync's shell) search the cwd before PATH, and no env can change that,
  // so a bash.exe or bd.exe in the project would run.
  const noChildren = () => process.platform === 'win32';

  // Exec the canonical composer through hooks/run-hook.cmd, run by /bin/sh:
  // the launcher takes the first bash on PATH outside the project (an
  // absolute entry can sit inside it, <proj>/node_modules/.bin), else $BASH
  // under the same check, and execs session-start with it. The composer's
  // own #!/usr/bin/env bash would take the first bash on PATH, wherever it
  // is. No usable bash: the launcher exits 0 with no output.
  // Returns null on failure, on Windows, OR on the composer's event-dedup
  // yielding an empty rapid re-run — a real payload always carries the
  // <EXTREMELY_IMPORTANT> injection marker.
  // The child's PATH stays cut; the PATH this process started with goes
  // along as BSP_HOST_PATH, data only, so the composer can say why bd is
  // missing (it only stats entries in it). Whether to say so is its call.
  // event: the hook's stdin JSON. OpenCode 2 names the session in it, as the
  // composer else takes two sessions of one service for the same event.
  const composeBootstrap = (event) => {
    if (noChildren()) return null;
    try {
      const text = execSync(
        `/bin/sh "${path.join(packageRoot, 'hooks/run-hook.cmd')}" session-start --emit-plain 2>/dev/null`,
        { encoding: 'utf8', timeout: 10000, ...inProject, ...(event ? { input: JSON.stringify(event) } : {}), env: { ...childEnv(), BSP_HOST_PATH: process.env.PATH ?? '' } }
      ).trim();
      return text.includes('EXTREMELY_IMPORTANT') ? text : null;
    } catch {
      return null;
    }
  };

  // Policy-free pointer fallback (composer missing/failed). Wrapped in the
  // marker so the injection guard stays idempotent.
  const pointer = () => {
    let memLine = '';
    if (!noChildren()) {
      try {
        memLine = execSync('bd memories 2>/dev/null', { encoding: 'utf8', timeout: 5000, ...inProject, env: childEnv() }).split('\n')[0] ?? '';
      } catch {
        // bd absent
      }
    }
    return [
      '<EXTREMELY_IMPORTANT>',
      'beads-superpowers: session composer unavailable in this environment.',
      'Load skills via the skill tool (start: using-superpowers).',
      memLine ? `${memLine} — search: bd memories <keyword>, fetch: bd recall <key>` : '',
      '</EXTREMELY_IMPORTANT>',
    ].filter(Boolean).join('\n');
  };

  return { composeBootstrap, pointer };
};

export const BeadsSuperpowersPlugin = async ({ client, directory }) => {
  const { composeBootstrap, pointer } = createComposer();
  const getBootstrapContent = () => (_bootstrapCache ??= composeBootstrap() || pointer());

  return {
    // Upstream: inject the skills path into live config so OpenCode discovers
    // the bundled skills without symlinks or config edits.
    config: async (config) => {
      config.skills = config.skills || {};
      config.skills.paths = config.skills.paths || [];
      if (!config.skills.paths.includes(skillsDir)) {
        config.skills.paths.push(skillsDir);
      }
    },

    // Upstream: inject bootstrap into the first user message of each session.
    // Fires on every agent step; the cache + marker guard keep it idempotent.
    'experimental.chat.messages.transform': async (_input, output) => {
      const bootstrap = getBootstrapContent();
      if (!bootstrap || !output.messages.length) return;
      const firstUser = output.messages.find(m => m.info.role === 'user');
      if (!firstUser || !firstUser.parts.length) return;
      if (firstUser.parts.some(p => isBootstrap(p, bootstrap))) return;
      if (await isChildSession(client?.session?.get && (id => client.session.get({ path: { id } })), firstUser.info.sessionID)) return;
      const ref = firstUser.parts[0];
      firstUser.parts.unshift({ ...ref, type: 'text', text: bootstrap });
    },

    // Fork delta: compaction resilience — re-compose fresh beads context after
    // context-window compaction (beads state has moved on; a stale cache is
    // also promoted here if the composer was briefly unavailable at startup).
    'experimental.session.compacting': async (_input, output) => {
      const fresh = composeBootstrap();
      if (fresh) _bootstrapCache = fresh;
      output.context.push(fresh || 'beads-superpowers is installed. Run skills via the skill tool.');
    },
  };
};

// name and description from a SKILL.md, one line each, and the text below them.
const readSkill = (id) => {
  const file = path.join(skillsDir, id, 'SKILL.md');
  const text = readFileSync(file, 'utf8');
  const m = text.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n?([\s\S]*)$/);
  const field = (k) => m?.[1].match(new RegExp(`^${k}:[ \\t]*(.*?)\\r?$`, 'm'))?.[1].replace(/^(["'])(.*)\1$/, '$2');
  const description = field('description');
  return { id, name: field('name') || id, ...(description ? { description } : {}), path: file, content: m ? m[2] : text };
};

// OpenCode 2. It calls setup once for each project that it opens.
const setup = async (ctx) => {
  // OpenCode 1 calls this too, with a context that has no skill domain.
  if (typeof ctx?.skill?.transform !== 'function' || typeof ctx?.session?.hook !== 'function') return;

  // One bad skill, or a throw in the callback, makes the host switch the whole
  // plugin off. So each skill fails alone.
  try {
    const skills = readdirSync(skillsDir).filter(n => existsSync(path.join(skillsDir, n, 'SKILL.md'))).map(readSkill);
    await ctx.skill.transform((draft) => {
      for (const skill of skills) {
        try { draft.add(skill); } catch (err) { console.error(`[beads-superpowers] skill "${skill.id}" refused:`, err); }
      }
    });
  } catch (err) {
    console.error('[beads-superpowers] skill registration failed:', err);
  }

  const { composeBootstrap, pointer } = createComposer(ctx.location?.directory);
  // One text for each session, so that its prompt prefix stays the same and the
  // host's cache holds. A compaction ends that prefix: compose again after it.
  const texts = new Map();
  const textFor = (sessionID, source) => {
    if (!texts.has(sessionID)) {
      remember(texts, sessionID, composeBootstrap({ session_id: `oc-${process.pid}-${sessionID}`, source }) || pointer());
    }
    return texts.get(sessionID);
  };
  const compacted = new Set();

  const inject = (hook) => async (event) => {
    try {
      if (!event.messages?.length) return;
      if (await isChildSession(ctx.session.get && (id => ctx.session.get({ sessionID: id })), event.sessionID)) return;
      const fresh = hook === 'context' && compacted.delete(event.sessionID);
      if (fresh) texts.delete(event.sessionID);
      const bootstrap = textFor(event.sessionID, fresh ? `compact-${Date.now()}` : 'startup');
      if (hook === 'compaction') compacted.add(event.sessionID);
      const firstUser = event.messages.find(m => m.role === 'user');
      if (!firstUser) {
        event.messages.push({ role: 'user', content: [{ type: 'text', text: bootstrap }] });
      } else if (firstUser.content?.length && !firstUser.content.some(p => isBootstrap(p, bootstrap))) {
        firstUser.content.unshift({ type: 'text', text: bootstrap });
      }
    } catch (err) {
      console.error('[beads-superpowers] session hook failed:', err);
    }
  };
  for (const hook of ['context', 'compaction', 'generate']) {
    try {
      await ctx.session.hook(hook, inject(hook));
    } catch (err) {
      console.error(`[beads-superpowers] could not register the ${hook} hook:`, err);
    }
  }
};

export default { id: 'beads-superpowers', server: BeadsSuperpowersPlugin, setup };
