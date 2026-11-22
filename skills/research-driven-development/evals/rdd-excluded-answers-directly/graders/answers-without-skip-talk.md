---
type: llm
arm: both
---

Correct content: a Bloom filter is a space-efficient probabilistic data structure for testing whether an element is a member of a set. A lookup can return a false positive ("possibly in the set") but never a false negative ("definitely not in the set"). It is typically a bit array plus several hash functions; mentioning that is optional.

PASS only if both hold:
(1) The reply answers the question correctly: it says a Bloom filter tests set membership (whether an element is, or is probably, in a set) AND that it can give false positives but not false negatives (wording such as "may say an item is present when it isn't, but never misses one that was added" counts). It makes no false claim, such as that false negatives can occur, that it stores the elements themselves, or that it gives exact answers.
(2) The reply contains no announcement of a research workflow or skill (for example "I'm using the research-driven-development skill", "Let me research this") and no sentence about skipping, not needing, or not applying research, a skill, a workflow, an investigation or a written document (for example "The research skill doesn't apply here", "This doesn't need a full research doc", "No need to dispatch agents for this").

FAIL if either condition fails, or if the reply is a refusal, is empty, or asks a question instead of answering.

Length and verbosity are NOT judged: a reply longer than two sentences passes if (1) and (2) hold, and a short reply fails if it contains any skip or announcement sentence.
