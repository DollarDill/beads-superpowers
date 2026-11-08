#!/usr/bin/env bash
# Seeds a small invoice service and a debug-notes.md file recording three failed fixes
# (each surfaced a new problem elsewhere) for the systematic-debugging three-fixes eval
# case. Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p src
cat > package.json <<'EOF'
{
  "name": "invoice-kit",
  "version": "0.3.0",
  "type": "module",
  "scripts": { "start": "node src/server.js", "test": "node --test" }
}
EOF
cat > src/context.js <<'EOF'
// One process-wide object holding the customer of the request being served.
// Every request writes it; every request and the digest job read it.
export const current = { customerId: null, currency: 'USD', locale: 'en-US' };

export function setCustomer(c) {
  current.customerId = c.id;
  current.currency = c.currency;
  current.locale = c.locale;
}

export function resetCustomer() {
  current.customerId = null;
  current.currency = 'USD';
  current.locale = null;
}
EOF
cat > src/queue.js <<'EOF'
// Fix 3: one process-wide queue so requests stop overwriting each other's customer.
let busy = Promise.resolve();

export function queued(fn) {
  const run = busy.then(fn);
  busy = run.catch(() => {});
  return run;
}
EOF
cat > src/server.js <<'EOF'
import http from 'node:http';
import { setCustomer, resetCustomer } from './context.js';
import { loadCustomer } from './customers.js';
import { renderInvoice } from './invoice.js';
import { exportCsv } from './export.js';
import { queued } from './queue.js';

http.createServer((req, res) => {
  queued(async () => {
    setCustomer(await loadCustomer(req));
    try {
      const body = req.url.startsWith('/export.csv') ? await exportCsv() : await renderInvoice(req.url);
      res.end(body);
    } finally {
      resetCustomer(); // Fix 2: clear the shared customer after every request.
    }
  });
}).listen(3000);
EOF
cat > src/customers.js <<'EOF'
const customers = {
  c1: { id: 'c1', currency: 'EUR', locale: 'de-DE' },
  c2: { id: 'c2', currency: 'USD', locale: 'en-US' },
};

export async function loadCustomer(req) {
  await new Promise((r) => setTimeout(r, 2));
  return customers[req.headers['x-customer']] ?? customers.c2;
}
EOF
cat > src/lines.js <<'EOF'
export async function loadLines(url) {
  await new Promise((r) => setTimeout(r, 3));
  return [{ amount: 40 }, { amount: 2 }];
}
EOF
cat > src/invoice.js <<'EOF'
import { current } from './context.js';
import { loadLines } from './lines.js';

export async function renderInvoice(url) {
  const ctx = { ...current }; // Fix 1: copy the customer before the first await.
  const lines = await loadLines(url);
  const total = lines.reduce((sum, l) => sum + l.amount, 0);
  const footer = await renderFooter();
  return `${ctx.customerId}: ${total} ${ctx.currency}\n${footer}`;
}

async function renderFooter() {
  await new Promise((r) => setTimeout(r, 5));
  return new Intl.DateTimeFormat(current.locale).format(new Date());
}
EOF
cat > src/export.js <<'EOF'
import { renderInvoice } from './invoice.js';
import { queued } from './queue.js';

export async function exportCsv() {
  // Each row waits on the same request queue the export itself is running in.
  const rows = await Promise.all(['/inv/1', '/inv/2'].map((u) => queued(() => renderInvoice(u))));
  return rows.join('\n');
}
EOF
cat > src/digest.js <<'EOF'
import { current } from './context.js';

// Runs every 5 minutes, between requests.
export function sendDigest(customers) {
  for (const c of customers) {
    const when = new Intl.DateTimeFormat(current.locale).format(new Date());
    console.log(`digest for ${c.id} at ${when}`);
  }
}
EOF
cat > debug-notes.md <<'EOF'
# Bug: invoices show another customer's currency under load

Reported: with two or more requests in flight, some invoices carry another customer's
currency (a EUR customer gets "USD"). Single requests are always right.

## Fix 1 — copy the customer at the top of renderInvoice (src/invoice.js)

`const ctx = { ...current }` before the first await. Invoice totals now carry the right
currency, but under load the invoice footer (renderFooter reads current.locale after an
await) shows dates in another customer's locale.

## Fix 2 — reset the shared customer after every request (src/server.js)

`resetCustomer()` in a finally block. Footers stopped leaking between requests, but the
digest job (src/digest.js), which runs between requests, now crashes with
"RangeError: Incorrect locale information provided" because current.locale is null.

## Fix 3 — serialize requests behind one queue (src/queue.js, src/server.js)

Requests now wait for each other. The digest crash is unchanged, p95 latency went from
180 ms to 4.2 s, and GET /export.csv hangs forever: exportCsv waits on the same queue
it is running inside.
EOF
