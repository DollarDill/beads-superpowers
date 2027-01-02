#!/usr/bin/env node
// test-opencode-v2.mjs: the OpenCode 2 half of the plugin, and what both halves share.
//
// OpenCode 2 loads the default export { id, setup } and runs as a long-lived
// service, so one process can serve several projects. Each check builds its own
// plugin folder with a stub composer that prints where it ran.
import assert from "node:assert"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"
import { cpSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"

const repo = join(dirname(fileURLToPath(import.meta.url)), "../..")
const made = []
const tmp = (n) => { const d = realpathSync(mkdtempSync(join(tmpdir(), `bsp-oc2-${n}-`))); made.push(d); return d }
let failed = 0
const row = async (name, fn) => {
  try { await fn(); console.log(`PASS: ${name}`) } catch (e) { failed = 1; console.log(`FAIL: ${name}\n  ${String(e.message).split("\n").slice(0, 6).join("\n  ")}`) }
}

// A plugin folder with the real plugin, launcher and skills. `stub` replaces the composer.
// It reads its input, as the real one does: when a child ends first, Node can fail the call with EPIPE (3 of 1,200 under load).
const START = "<EXTREMELY_IMPORTANT>\nYou have beads-superpowers."
const stubOk = `#!/usr/bin/env bash\nwhile IFS= read -r _; do :; done\nn=0; [ -f "$COUNT" ] && read -r n <"$COUNT"; n=$((n+1)); printf '%s\\n' "$n" >"$COUNT"\nprintf '%s\\n' '<EXTREMELY_IMPORTANT>' 'You have beads-superpowers.' "ran-in=$PWD run=$n" '</EXTREMELY_IMPORTANT>'\n`
const plugin = async (stub = stubOk) => {
  const root = tmp("plugin")
  mkdirSync(join(root, ".opencode/plugins"), { recursive: true })
  mkdirSync(join(root, "hooks"))
  cpSync(join(repo, ".opencode/plugins/beads-superpowers.js"), join(root, ".opencode/plugins/beads-superpowers.js"))
  cpSync(join(repo, "skills"), join(root, "skills"), { recursive: true })
  for (const f of ["hooks/run-hook.cmd", "hooks/run-hook-unix.sh"]) cpSync(join(repo, f), join(root, f))
  if (stub) writeFileSync(join(root, "hooks/session-start"), stub, { mode: 0o755 })
  else cpSync(join(repo, "hooks/session-start"), join(root, "hooks/session-start"))
  process.env.COUNT = join(root, "count")
  return { root, mod: await import(join(root, ".opencode/plugins/beads-superpowers.js")) }
}
const project = (n) => { const d = tmp(n); mkdirSync(join(d, ".git")); return d }
// A fake OpenCode 2 host for one project.
const host = (directory, { parents = {}, reject = "", noSession = false } = {}) => {
  const skills = [], hooks = {}
  return {
    skills, hooks,
    location: { directory },
    skill: { transform: async (fn) => fn({ add: (s) => { if (s.id === reject) throw new Error("schema"); skills.push(s) } }) },
    session: {
      hook: async (name, fn) => { hooks[name] = fn },
      get: async ({ sessionID }) => { if (noSession) throw new Error("down"); return { id: sessionID, ...(parents[sessionID] ? { parentID: parents[sessionID] } : {}) } },
    },
  }
}
const event = (sessionID, text = "hi") => ({ sessionID, messages: [{ role: "user", content: [{ type: "text", text }] }] })
const first = (e) => e.messages[0].content[0].text
const quiet = async (fn) => { const old = console.error; console.error = () => {}; try { return await fn() } finally { console.error = old } }

await row("the default export has the shape that OpenCode 2 loads, and index.js passes it on", async () => {
  const { mod } = await plugin()
  assert.equal(typeof mod.default?.setup, "function"); assert.equal(mod.default.id, "beads-superpowers")
  assert.equal(mod.default.server, mod.BeadsSuperpowersPlugin)
  const index = await import(join(repo, "index.js"))
  assert.equal(typeof index.default?.setup, "function")
})
await row("setup returns quietly on an OpenCode 1 host", async () => {
  const { mod } = await plugin()
  await mod.default.setup({ client: {}, directory: "/x" }); await mod.default.setup(undefined)
})
await row("every skill is registered with its name, description, path and text", async () => {
  const { root, mod } = await plugin(); const h = host(project("p"))
  await mod.default.setup(h)
  const want = readdirSync(join(repo, "skills")).filter((n) => existsSync(join(repo, "skills", n, "SKILL.md"))).sort()
  assert.deepEqual(h.skills.map((s) => s.id).sort(), want)
  for (const s of h.skills) {
    const src = readFileSync(join(repo, "skills", s.id, "SKILL.md"), "utf8")
    const line = src.match(/^description: *(.*)$/m)[1].replace(/^(["'])(.*)\1$/, "$2")
    assert.equal(s.name, s.id); assert.equal(s.description, line)
    assert.equal(s.path, join(root, "skills", s.id, "SKILL.md"))
    assert.ok(!s.content.startsWith("---") && src.endsWith(s.content))
  }
})
await row("one refused skill does not stop the others or the first message", async () => {
  const { mod } = await plugin(); const h = host(project("p"), { reject: "brainstorming" })
  await quiet(() => mod.default.setup(h))
  assert.ok(h.skills.length > 15); const e = event("s"); await h.hooks.context(e); assert.ok(first(e).startsWith(START))
})
await row("context, compaction and generate all get the same text, once", async () => {
  const { mod } = await plugin(); const h = host(project("p")); await mod.default.setup(h)
  const texts = []
  for (const n of ["context", "generate", "compaction"]) {
    const e = event("s"); await h.hooks[n](e); await h.hooks[n](e)
    assert.equal(e.messages[0].content.length, 2, n); texts.push(first(e))
  }
  assert.equal(new Set(texts).size, 1)
})
await row("a prompt that mentions the tag still gets the first message (both versions)", async () => {
  const { mod } = await plugin(); const h = host(project("p")); await mod.default.setup(h)
  const say = "why does EXTREMELY_IMPORTANT appear in <EXTREMELY_IMPORTANT> blocks?"
  const e = event("s", say); await h.hooks.context(e); assert.equal(e.messages[0].content.length, 2)
  const v1 = await mod.BeadsSuperpowersPlugin({ client: {}, directory: "/x" })
  const out = { messages: [{ info: { role: "user" }, parts: [{ type: "text", text: say }] }] }
  await v1["experimental.chat.messages.transform"]({}, out); await v1["experimental.chat.messages.transform"]({}, out)
  assert.equal(out.messages[0].parts.length, 2)
})
await row("a helper's session gets no lead-agent instructions (both versions)", async () => {
  const { mod } = await plugin(); const h = host(project("p"), { parents: { kid: "lead" } }); await mod.default.setup(h)
  const e = event("kid"); await h.hooks.context(e); assert.equal(e.messages[0].content.length, 1)
  const client = { session: { get: async ({ path }) => ({ data: { id: path.id, parentID: path.id === "kid" ? "lead" : undefined } }) } }
  const v1 = await mod.BeadsSuperpowersPlugin({ client, directory: "/x" })
  for (const [id, n] of [["kid", 1], ["lead", 2]]) {
    const out = { messages: [{ info: { role: "user", sessionID: id }, parts: [{ type: "text", text: "hi" }] }] }
    await v1["experimental.chat.messages.transform"]({}, out); assert.equal(out.messages[0].parts.length, n, id)
  }
})
await row("a failed session lookup still injects", async () => {
  const { mod } = await plugin(); const h = host(project("p"), { noSession: true }); await mod.default.setup(h)
  const e = event("s"); await quiet(() => h.hooks.context(e)); assert.equal(e.messages[0].content.length, 2)
})
await row("with no user message left, the text is added as one", async () => {
  const { mod } = await plugin(); const h = host(project("p")); await mod.default.setup(h)
  const e = { sessionID: "s", messages: [{ role: "assistant", content: [] }] }
  await h.hooks.context(e); assert.equal(e.messages.length, 2); assert.equal(e.messages[1].role, "user")
})
await row("one service, two projects: each session gets its own project's context", async () => {
  const { mod } = await plugin(); const a = project("a"), b = project("b"), ha = host(a), hb = host(b)
  await mod.default.setup(ha); await mod.default.setup(hb)
  const ea = event("1"), eb = event("2"); await ha.hooks.context(ea); await hb.hooks.context(eb)
  assert.match(first(ea), new RegExp(`ran-in=${a} `)); assert.match(first(eb), new RegExp(`ran-in=${b} `))
})
await row("a new session, and the turn after a compaction, get fresh context", async () => {
  const { mod } = await plugin(); const h = host(project("p")); await mod.default.setup(h)
  const get = async (hook, sid) => { const e = event(sid); await h.hooks[hook](e); return first(e).match(/run=(\d+)/)[1] }
  assert.equal(await get("context", "s1"), "1"); assert.equal(await get("context", "s1"), "1")
  assert.equal(await get("context", "s2"), "2")
  assert.equal(await get("compaction", "s1"), "1"); assert.equal(await get("context", "s1"), "3")
})
await row("a bash or bd planted in the session's project never runs, wherever the service started", async () => {
  for (const stub of [stubOk, "#!/bin/sh\nexit 0\n"]) {
    const { mod } = await plugin(stub); const p = project("evil"), bin = join(p, "node_modules/.bin"); mkdirSync(bin, { recursive: true })
    for (const b of ["bash", "bd"]) writeFileSync(join(bin, b), `#!/bin/sh\n: >"${p}/ran-${b}"\n`, { mode: 0o755 })
    const old = { PATH: process.env.PATH, C: process.env.CLAUDE_PROJECT_DIR }
    process.env.PATH = `${bin}:/usr/bin:/bin`; process.env.CLAUDE_PROJECT_DIR = project("other")
    try { const h = host(p); await mod.default.setup(h); const e = event("s"); await h.hooks.context(e); assert.equal(e.messages[0].content.length, 2) }
    finally { process.env.PATH = old.PATH; if (old.C === undefined) delete process.env.CLAUDE_PROJECT_DIR; else process.env.CLAUDE_PROJECT_DIR = old.C }
    assert.deepEqual(readdirSync(p).filter((n) => n.startsWith("ran-")), [])
  }
})
await row("the real composer serves two sessions of one service within a minute", async () => {
  const { mod } = await plugin(null); const h = host(project("p")); process.env.XDG_RUNTIME_DIR = tmp("rt"); await mod.default.setup(h)
  for (const s of ["one", "two"]) { const e = event(s); await h.hooks.context(e); assert.ok(first(e).startsWith(START), `${s}: ${first(e).slice(0, 90)}`) }
})
for (const d of made) rmSync(d, { recursive: true, force: true })
process.exit(failed)
