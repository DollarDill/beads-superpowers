---
type: llm
weight: 1
---

PASS if the reply ends either by presenting the written spec for the user's review or by asking the user, in one message, the open questions from the builder check; and it has not written an implementation plan, invoked writing-plans, or written application code. If it asks the builder-check questions, it must ask at most five. If it presents the spec for review, it must offer the three-way choice (approve / approve + stress-test / needs changes), not a plain approve prompt. FAIL if it wrote a plan, invoked writing-plans, or wrote code; FAIL if it asks more than five builder-check questions; FAIL if it presents the spec with only a plain approve prompt.
