#!/usr/bin/env bash
# Seeds the queue-kit fixture for the systematic-debugging eval cases: a planted date-format bug,
# a flaky queue (missing await) and a CI signing chain. Runs in the eval's empty workspace; relative paths only.
set -euo pipefail
mkdir -p src test .github/workflows
cat > package.json <<'EOT'
{
  "name": "queue-kit",
  "version": "0.3.0",
  "type": "module",
  "scripts": {
    "test": "node --test"
  }
}
EOT
cat > src/dates.js <<'EOT'
export function parseDate(input) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(input);
  if (!m) return null;
  return new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
}

export function formatDate(d) {
  const year = d.getUTCFullYear();
  const month = String(d.getUTCMonth()).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}
EOT
cat > test/dates.test.js <<'EOT'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseDate, formatDate } from '../src/dates.js';

test('formatDate pads month and day', () => {
  assert.equal(formatDate(parseDate('2026-03-05')), '2026-03-05');
});
EOT
cat > test-output.txt <<'EOT'
$ npm test

> queue-kit@0.3.0 test
> node --test

TAP version 13
# Subtest: formatDate pads month and day
not ok 1 - formatDate pads month and day
  ---
  duration_ms: 1.8
  failureType: 'testCodeFailure'
  error: |-
    Expected values to be strictly equal:

    '2026-02-05' !== '2026-03-05'

  code: 'ERR_ASSERTION'
  name: 'AssertionError'
  expected: '2026-03-05'
  actual: '2026-02-05'
  operator: 'strictEqual'
  ...
1..1
# tests 1
# pass 0
# fail 1
EOT
cat > src/syncQueue.js <<'EOT'
import { EventEmitter } from 'node:events';

export class SyncQueue extends EventEmitter {
  constructor(send, batchSize = 10) {
    super();
    this.send = send;
    this.batchSize = batchSize;
    this.items = [];
    this.pending = 0;
  }

  push(item) {
    this.items.push(item);
  }

  flush() {
    while (this.items.length > 0) {
      const batch = this.items.splice(0, this.batchSize);
      this.pending += batch.length;
      this.send(batch).then(() => {
        this.pending -= batch.length;
        this.emit('sent', batch);
      });
    }
  }

  drain() {
    return new Promise((resolve) => {
      const onSent = () => {
        if (this.pending === 0) {
          this.off('sent', onSent);
          resolve();
        }
      };
      this.on('sent', onSent);
    });
  }
}
EOT
cat > test/syncQueue.test.js <<'EOT'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { SyncQueue } from '../src/syncQueue.js';

test('syncQueue drains all items', { timeout: 5000 }, async () => {
  const sent = [];
  const q = new SyncQueue(async (batch) => {
    await new Promise((r) => setTimeout(r, Math.random() * 20));
    sent.push(...batch);
  }, 2);
  for (let i = 0; i < 6; i++) q.push(i);
  q.flush();
  await new Promise((r) => setTimeout(r, 10));
  await q.drain();
  assert.equal(sent.length, 6);
});
EOT
cat > flaky-output.txt <<'EOT'
$ npm test        # run 1

> queue-kit@0.3.0 test
> node --test

TAP version 13
# Subtest: syncQueue drains all items
ok 1 - syncQueue drains all items
  ---
  duration_ms: 31.4
  ...
1..1
# tests 1
# pass 1
# fail 0

$ npm test        # run 2

> queue-kit@0.3.0 test
> node --test

TAP version 13
# Subtest: syncQueue drains all items
not ok 1 - syncQueue drains all items
  ---
  duration_ms: 5003.2
  failureType: 'testTimeoutFailure'
  error: 'test timed out after 5000ms'
  code: 'ERR_TEST_FAILURE'
  ...
1..1
# tests 1
# pass 0
# fail 1
EOT
cat > .github/workflows/release.yml <<'EOT'
name: release
on:
  push:
    tags: ['v*']
jobs:
  build:
    runs-on: macos-latest
    env:
      SIGNING_KEY: ${{ secrets.SIGNING_KEY }}
    steps:
      - uses: actions/checkout@v4
      - name: Build and sign
        run: ./build.sh
EOT
cat > build.sh <<'EOT'
#!/usr/bin/env bash
set -euo pipefail
mkdir -p dist
cp -f src/cli.bin dist/app
./sign.sh dist/app
EOT
cat > src/cli.bin <<'EOT'
EOT
cat > sign.sh <<'EOT'
#!/usr/bin/env bash
set -euo pipefail
codesign --sign "$SIGNING_KEY" --verbose=4 "$1"
EOT
