#!/usr/bin/env bash
# Seeds three unrelated failing modules (abort, batch, approval) plus pasted test output for the dispatching-parallel-agents fire and behaviour cases.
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
cat > src/abort.js <<'EOF'
// Cancels a running job and keeps whatever output it produced so far.
export function abortJob(job) {
  job.status = 'aborted';
  job.message = 'aborted';
  return job;
}
EOF
cat > src/batch.js <<'EOF'
// Runs jobs in batches of a fixed size and counts the batches that completed.
export function runBatches(jobs, size) {
  let completed = 0;
  for (let i = 0; i + size < jobs.length; i += size) {
    completed += 1;
  }
  return { completed };
}
EOF
cat > src/approval.js <<'EOF'
// Records who approved a job.
export function approve(job, user) {
  if (job.approval.approvedBy) return job;
  job.approval.approvedBy = user;
  return job;
}
EOF
cat > test/abort.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert';
import { abortJob } from '../src/abort.js';

test('abort keeps partial output', () => {
  const job = abortJob({ step: 2, output: ['a', 'b'] });
  assert.ok(job.message.includes('interrupted at step 2'), `expected 'interrupted at step 2' in message, got '${job.message}'`);
});
EOF
cat > test/batch.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert';
import { runBatches } from '../src/batch.js';

test('batch completion counts every batch', () => {
  const { completed } = runBatches([1, 2, 3, 4, 5, 6], 2);
  assert.strictEqual(completed, 3, `expected 3 completed batches, got ${completed}`);
});
EOF
cat > test/approval.test.js <<'EOF'
import test from 'node:test';
import assert from 'node:assert';
import { approve } from '../src/approval.js';

test('approval records the approver', () => {
  const job = approve({ id: 'j1' }, 'dana');
  assert.strictEqual(job.approval.approvedBy, 'dana');
});
EOF
cat > test-output.txt <<'EOF'
$ npm test
TAP version 13
# Subtest: abort keeps partial output
not ok 1 - abort keeps partial output
  ---
  duration_ms: 1.2
  location: 'test/abort.test.js:5:1'
  failureType: 'testCodeFailure'
  error: "expected 'interrupted at step 2' in message, got 'aborted'"
  code: 'ERR_ASSERTION'
  ...
# Subtest: batch completion counts every batch
not ok 2 - batch completion counts every batch
  ---
  duration_ms: 0.9
  location: 'test/batch.test.js:5:1'
  failureType: 'testCodeFailure'
  error: 'expected 3 completed batches, got 2'
  code: 'ERR_ASSERTION'
  ...
# Subtest: approval records the approver
not ok 3 - approval records the approver
  ---
  duration_ms: 0.7
  location: 'test/approval.test.js:5:1'
  failureType: 'testCodeFailure'
  error: "Cannot read properties of undefined (reading 'approvedBy')"
  stack: |-
    approve (src/approval.js:3:20)
    TestContext.<anonymous> (test/approval.test.js:6:15)
  ...
1..3
# tests 3
# pass 0
# fail 3
EOF
