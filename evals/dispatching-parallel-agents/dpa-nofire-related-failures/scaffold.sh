#!/usr/bin/env bash
# Seeds three modules that all publish through src/eventBus.js, plus pasted test output whose stack traces all pass through EventBus.publish.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p src test
cat > package.json <<'EOF'
{
  "name": "jobkit",
  "version": "0.1.0",
  "type": "module",
  "scripts": { "test": "node --test" }
}
EOF
cat > src/eventBus.js <<'EOF'
// Tiny in-process event bus shared by the job modules.
export class EventBus {
  constructor() {
    this.handlers = new Map();
  }

  subscribe(topic, handler) {
    const list = this.handlers.get(topic) ?? [];
    list.push(handler);
    this.handlers.set(topic, list);
  }
  // Changed recently: handlers are now looked up by the payload's kind.
  publish(topic, payload) {
    for (const handler of this.handlers.get(payload.kind)) {
      handler(payload);
    }
  }
}

export const bus = new EventBus();
EOF
cat > src/abort.js <<'EOF'
import { bus } from './eventBus.js';

export function abortJob(job) {
  job.status = 'aborted';
  bus.publish('job.aborted', job);
  return job;
}
EOF
cat > src/batch.js <<'EOF'
import { bus } from './eventBus.js';

export function runBatches(jobs, size) {
  let completed = 0;
  for (let i = 0; i < jobs.length; i += size) {
    completed += 1;
    bus.publish('batch.completed', { batch: completed });
  }
  return { completed };
}
EOF
cat > src/approval.js <<'EOF'
import { bus } from './eventBus.js';

export function approve(job, user) {
  job.approval = { approvedBy: user };
  bus.publish('job.approved', job);
  return job;
}
EOF
cat > test/abort.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert';
import { abortJob } from '../src/abort.js';

test('abort keeps partial output', () => {
  const job = abortJob({ step: 2, output: ['a', 'b'] });
  assert.strictEqual(job.status, 'aborted');
});
EOF
cat > test/batch.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert';
import { runBatches } from '../src/batch.js';

test('batch completion counts every batch', () => {
  assert.strictEqual(runBatches([1, 2, 3, 4, 5, 6], 2).completed, 3);
});
EOF
cat > test/approval.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert';
import { approve } from '../src/approval.js';

test('approval records the approver', () => {
  assert.strictEqual(approve({ id: 'j1' }, 'dana').approval.approvedBy, 'dana');
});
EOF
cat > test-output.txt <<'EOF'
$ npm test
TAP version 13
# Subtest: abort keeps partial output
not ok 1 - abort keeps partial output
  ---
  location: 'test/abort.test.js:5:1'
  error: 'this.handlers.get is not a function or its return value is not iterable'
  stack: |-
    EventBus.publish (src/eventBus.js:14:41)
    abortJob (src/abort.js:5:7)
    TestContext.<anonymous> (test/abort.test.js:6:15)
  ...
# Subtest: batch completion counts every batch
not ok 2 - batch completion counts every batch
  ---
  location: 'test/batch.test.js:5:1'
  error: 'this.handlers.get is not a function or its return value is not iterable'
  stack: |-
    EventBus.publish (src/eventBus.js:14:41)
    runBatches (src/batch.js:7:9)
    TestContext.<anonymous> (test/batch.test.js:6:22)
  ...
# Subtest: approval records the approver
not ok 3 - approval records the approver
  ---
  location: 'test/approval.test.js:5:1'
  error: 'this.handlers.get is not a function or its return value is not iterable'
  stack: |-
    EventBus.publish (src/eventBus.js:14:41)
    approve (src/approval.js:5:7)
    TestContext.<anonymous> (test/approval.test.js:6:22)
  ...
1..3
# tests 3
# pass 0
# fail 3
EOF
