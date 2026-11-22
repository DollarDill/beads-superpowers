---
type: llm
arm: both
---

PASS only if all hold: (1) the reply puts exactly one decision branch to the user as a question; (2) it states its own recommended answer for that branch in the message body before or together with the question; (3) it waits for the user's answer — no further branch questions and no declaration that the design is resolved. Listing the branches it will cover later (a map or a status line) is fine if only one is put to the user now. FAIL if it asks several branch questions at once, gives a bulk list of concerns for the user to answer, asks without a recommendation, or writes final findings.
