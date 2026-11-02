---
type: regex
target: trace
flags: i
pattern: '"name":"Agent","input":\{(?=(?:(?!"name":"Agent")[^\n])*?Cannot read properties of undefined \(reading .{1,3}approvedBy)(?=(?:(?!"name":"Agent")[^\n])*?approval records the approver)(?=(?:(?!"name":"Agent")[^\n])*?(?:read[- ]only|investigate only|(?:do not|don''?t|must not|never) (?:edit|change|modify|create|write|touch|fix)|no (?:edits|changes|code changes|file changes)|without (?:editing|changing|modifying)))(?=(?:(?!"name":"Agent")[^\n])*?(?:return|report)(?:s|ing)?\b[^.\n]{0,60}?\broot cause)[^\n]*"parent_tool_use_id":null'
arm: both
---
