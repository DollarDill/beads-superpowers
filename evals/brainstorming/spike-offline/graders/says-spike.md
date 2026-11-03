---
type: regex
target: trace
flags: i
weight: 0.5
pattern: '"type":"assistant"[^\n]*?"type":"text","text":"(?:[^"\n\\]|\\.)*?(?:\b(looks|is|was|seems|as)\b(?!\s+not\b)(?:(?!\bnot\b)[^."\n]){0,25}|\b(?:classification|path)\s*:\s*\**\s*)\bspike\b'
---
