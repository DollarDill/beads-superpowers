// fake-model.mjs <script.json>: a model that costs nothing. The script is a list of
// { name, input } tool calls. It plays them in order, one for each request, and then
// ends its turn. A request without that tool comes from the mock user or the judge: "ok".
import http from 'http'; import fs from 'fs';
const script = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
http.createServer((q, r) => { let b = ''; q.on('data', c => b += c); q.on('end', () => {
  const json = (o) => { r.writeHead(200, { 'content-type': 'application/json' }); r.end(JSON.stringify(o)); };
  if (q.url.includes('count_tokens')) return json({ input_tokens: 1 });
  let j = {}; try { j = JSON.parse(b); } catch {}
  // The results so far say how far this session is, so several sessions can run at once.
  const done = (j.messages || []).flatMap(m => Array.isArray(m.content) ? m.content : []).filter(c => c.type === 'tool_result').length;
  const next = script[done], call = next && (j.tools || []).some(t => t.name === next.name);
  const block = call ? { type: 'tool_use', id: `t${done}`, name: next.name, input: {} } : { type: 'text', text: '' };
  const delta = call ? { type: 'input_json_delta', partial_json: JSON.stringify(next.input) } : { type: 'text_delta', text: 'ok' };
  const stop_reason = call ? 'tool_use' : 'end_turn';
  const message = { id: `m${Math.random()}`, type: 'message', role: 'assistant', model: j.model, content: [], stop_reason: null, stop_sequence: null, usage: { input_tokens: 1, output_tokens: 1 } };
  if (!j.stream) return json({ ...message, stop_reason, content: [call ? { ...block, input: next.input } : { type: 'text', text: 'ok' }] });
  r.writeHead(200, { 'content-type': 'text/event-stream' });
  for (const [type, o] of [['message_start', { message }], ['content_block_start', { index: 0, content_block: block }], ['content_block_delta', { index: 0, delta }],
    ['content_block_stop', { index: 0 }], ['message_delta', { delta: { stop_reason, stop_sequence: null }, usage: { output_tokens: 1 } }], ['message_stop', {}]])
    r.write(`event: ${type}\ndata: ${JSON.stringify({ type, ...o })}\n\n`);
  r.end();
}); }).listen(8098, '127.0.0.1');
