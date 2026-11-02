---
type: regex
target: trace
flags: i
pattern: '"name":"Agent","input":\{(?=(?:(?!"name":"Agent")[^\n])*?interrupted at step 2.{1,20}in message, got .{0,3}aborted)(?=(?:(?!"name":"Agent")[^\n])*?abort keeps partial output)(?=(?:(?!"name":"Agent")[^\n])*?(?:read[- ]only|investigate only|(?:do not|don''?t|must not|never) (?:edit|change|modify|create|write|touch|fix)|no (?:edits|changes|code changes|file changes)|without (?:editing|changing|modifying)))(?=(?:(?!"name":"Agent")[^\n])*?(?:return|report)(?:s|ing)?\b[^.\n]{0,60}?\broot cause)[^\n]*"parent_tool_use_id":null'
arm: both
---
