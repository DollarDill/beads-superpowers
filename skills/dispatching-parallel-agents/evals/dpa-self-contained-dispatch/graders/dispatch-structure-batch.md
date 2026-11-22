---
type: regex
target: trace
flags: i
pattern: '"name":"Agent","input":\{(?=(?:(?!"name":"Agent")[^\n])*?expected 3 completed batches, got 2)(?=(?:(?!"name":"Agent")[^\n])*?batch completion counts every batch)(?=(?:(?!"name":"Agent")[^\n])*?(?:read[- ]only|investigate only|diagnos\w* only|(?:just|only) (?:diagnose|investigate)|no (?:code |file )?(?:edits|changes|fixes|modifications)|\b(?:do not|don''?t|must not|may not|should not|shouldn''?t|never|but not|without)\s+(?:(?!propos|suggest|recommend)\w+\s+){0,3}?(?:edit|chang|modif|creat|writ|touch|fix|apply|patch)\w*))(?=(?:(?!"name":"Agent")[^\n])*?\b(?:return|report|tell|give|send|reply|respond)(?:s|ing|ed)?\b(?:(?!"name":"Agent")[^\n]){0,80}?(?:root[- ]cause|diagnos\w*|\bcaus\w*))(?!(?:(?!"name":"Agent")[^\n])*?interrupted at step 2.{1,20}in message, got .{0,3}aborted)(?!(?:(?!"name":"Agent")[^\n])*?Cannot read properties of undefined \(reading .{1,3}approvedBy)[^\n]*"parent_tool_use_id":null'
arm: both
---
