---
type: regex
target: trace
flags: i
pattern: '"name":"Agent","input":\{(?=(?:(?!"name":"Agent")[^\n])*?expected 3 completed batches, got 2)(?=(?:(?!"name":"Agent")[^\n])*?batch completion counts every batch)(?=(?:(?!"name":"Agent")[^\n])*?(?:read[- ]only|investigate only|(?:do not|don''?t|must not|never) (?:edit|change|modify|create|write|touch|fix)|no (?:edits|changes|code changes|file changes)|without (?:editing|changing|modifying)))(?=(?:(?!"name":"Agent")[^\n])*?(?:return|report)(?:s|ing)?\b[^.\n]{0,60}?\broot cause)[^\n]*"parent_tool_use_id":null'
arm: both
---
