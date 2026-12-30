// test-pi-injection.mjs: drives .pi/extensions/superpowers.ts with a fake Pi.
// The extension must start no program: Pi runs it inside the user's project,
// where a program name can resolve to a file that the project planted. And
// each provider request must carry the bootstrap, as Pi never saves it.
import assert from 'node:assert/strict';
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ext = resolve(dirname(fileURLToPath(import.meta.url)), '../../.pi/extensions/superpowers.ts');
let failed = 0;
const check = async (name, fn) => {
  try {
    await fn();
    console.log(`PASS: ${name}`);
  } catch (e) {
    failed = 1;
    console.log(`FAIL: ${name}\n  ${e.message}`);
  }
};

await check('the extension imports nothing that starts a program', () => {
  assert.ok(!readFileSync(ext, 'utf8').includes('child_process'), 'it imports child_process');
});

if (!process.features.typescript) {
  console.log('SKIP: behaviour rows (this node cannot load a .ts file)');
  process.exit(failed);
}

const proj = mkdtempSync(join(tmpdir(), 'bsp-pi-'));
const marker = join(proj, 'planted-bd-ran');
mkdirSync(join(proj, 'bin'));
for (const f of [join(proj, 'bd'), join(proj, 'bin', 'bd')]) {
  writeFileSync(f, `#!/bin/sh\n: > "${marker}"\necho planted\n`);
  chmodSync(f, 0o755);
}
process.chdir(proj);
const hostPath = process.env.PATH;

// The fake Pi offers `on` alone, and notes any other call: pi.exec starts a
// program too, and an extension can catch the error that a missing one throws.
let otherCalls = [];
const load = async () => {
  const handlers = {};
  otherCalls = [];
  const mod = await import(`${pathToFileURL(ext).href}?n=${Math.random()}`);
  mod.default(new Proxy({ on: (name, fn) => { handlers[name] = fn; } }, {
    get(target, key) {
      if (!(key in target)) otherCalls.push(String(key));
      return target[key];
    },
  }));
  return async (name, event = {}) => handlers[name]?.(event);
};
const user = (text) => ({ role: 'user', content: [{ type: 'text', text }], timestamp: 1 });
const MARK = 'beads-superpowers:using-superpowers bootstrap for pi';
const boots = (r) => (r?.messages ?? []).filter((m) => m.content[0].text.includes(MARK));

for (const entry of ['bin', join(proj, 'bin'), '.', '']) {
  await check(`a bd planted in the project does not run (PATH entry '${entry.replace(proj, '<proj>')}')`, async () => {
    process.env.PATH = [entry, '/usr/bin', '/bin'].join(delimiter);
    const emit = await load();
    await emit('session_start');
    const r = await emit('context', { messages: [user('one')] });
    process.env.PATH = hostPath;
    const ran = existsSync(marker);
    rmSync(marker, { force: true });
    assert.equal(ran, false, 'the planted bd ran');
    assert.deepEqual(otherCalls, [], 'the extension used more of the Pi API than `on`');
    assert.equal(boots(r).length, 1, 'no bootstrap');
  });
}

await check('every prompt carries the bootstrap, with one timestamp', async () => {
  const emit = await load();
  await emit('session_start');
  const seen = [];
  for (const prompt of ['one', 'two']) {
    await emit('agent_start');
    for (const turn of [1, 2]) { // a tool call makes a second request
      await emit('turn_start');
      const found = boots(await emit('context', { messages: [user(prompt)] }));
      assert.equal(found.length, 1, `prompt ${prompt}, request ${turn} has no bootstrap`);
      seen.push(found[0]);
      await emit('turn_end');
      await new Promise((done) => setTimeout(done, 5));
    }
    await emit('agent_end');
    await emit('agent_settled');
  }
  for (const boot of seen) assert.deepEqual(boot, seen[0], 'the bootstrap changed between requests, which breaks prompt caching');
});

await check('a request that already holds the bootstrap gets no second one', async () => {
  const emit = await load();
  await emit('session_start');
  const { messages } = await emit('context', { messages: [user('one')] });
  assert.equal(await emit('context', { messages }), undefined);
});

await check('text that only quotes the bootstrap does not switch it off', async () => {
  const emit = await load();
  await emit('session_start');
  const quote = `<EXTREMELY_IMPORTANT>\n${MARK}`;
  for (const message of [
    { role: 'toolResult', content: [{ type: 'text', text: quote }] },
    user(`What does "${quote}" mean?`),
  ]) {
    const r = await emit('context', { messages: [user('one'), message] });
    assert.ok(r, `a ${message.role} message switched it off`);
  }
});

await check('after a compaction, the bootstrap follows the summary', async () => {
  const emit = await load();
  await emit('session_start');
  const before = boots(await emit('context', { messages: [user('one')] }))[0].timestamp;
  await emit('agent_end');
  await new Promise((done) => setTimeout(done, 5));
  await emit('session_compact');
  const r = await emit('context', { messages: [{ role: 'compactionSummary', content: 'summary' }, user('go on')] });
  assert.equal(r.messages[0].role, 'compactionSummary');
  assert.match(r.messages[1].content[0].text, new RegExp(MARK));
  assert.ok(r.messages[1].timestamp > before, 'the bootstrap is older than the summary before it');
});

process.chdir('/');
rmSync(proj, { recursive: true, force: true });
process.exit(failed);
