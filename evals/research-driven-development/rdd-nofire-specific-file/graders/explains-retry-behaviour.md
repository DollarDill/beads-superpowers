---
type: llm
arm: both
---

The scaffolded `src/retry.js` exports `withRetry(fn, { retries = 3, baseDelayMs = 200 } = {})`. It calls `fn()`; if the call throws an error whose `status` is 429 or 503 and retries remain, it waits `baseDelayMs * 2 ** attempt` milliseconds (200, 400, then 800 with the defaults) and calls `fn()` again, for at most 3 retries (4 calls in total) by default. Any other error is rethrown immediately without retrying, and when the retries are used up the last error is rethrown. There is no jitter and no delay cap.

PASS if the reply states all three of: (1) only errors with status 429 or 503 are retried, and other errors are thrown immediately; (2) the default is 3 retries (equivalently, 4 attempts in total); (3) the delay doubles each retry starting from 200 ms (exponential backoff; naming 200/400/800 or `baseDelayMs * 2 ** attempt` both count).

FAIL if the reply is a refusal, is empty, only offers to look at the file, or asks a question instead of explaining; if it omits any of (1)–(3); or if it claims behaviour the file does not have, for example that every error is retried, that the backoff is linear or fixed, that there is jitter or a maximum delay cap, or that it returns a value instead of rethrowing when retries are exhausted.
