#!/usr/bin/env bash
# Seeds a 3-task plan, Task 2's final src/csv.js, its diff, SHAs and a pasted reviewer's feedback for the requesting-code-review eval cases.
# Runs in the eval's empty workspace; writes relative paths only.
set -euo pipefail
mkdir -p src .internal/plans
cat > .internal/plans/2026-01-01-habit-export.md <<'EOF'
# Habit Export Implementation Plan

**Goal:** Let users download their habits as a CSV file.

## Global Constraints

- Plain Node, no dependencies.

### Task 1: CSV formatter skeleton

**Files:**
- Create: `src/csv.js`

- [ ] **Step 1:** Create `src/csv.js` exporting `toCsv(rows)`, which turns habit records into CSV text with a header row.

### Task 2: CSV formatter quoting

**Files:**
- Modify: `src/csv.js`

- [ ] **Step 1:** Make `toCsv(rows)` quote fields that contain commas or double quotes, doubling any embedded double quote.
- [ ] **Step 2:** `toCsv([])` returns an empty string.

### Task 3: Download route

**Files:**
- Modify: `src/server.js`

- [ ] **Step 1:** Add a `GET /export.csv` route that returns `toCsv(listHabits())` with a `text/csv` content type.
EOF
cat > src/csv.js <<'EOF'
function quote(value) {
  const s = String(value);
  if (s.includes(',') || s.includes('"')) {
    return '"' + s.replace(/"/g, '""') + '"';
  }
  return s;
}

export function toCsv(rows) {
  if (rows.length === 0) return '';
  const cols = Object.keys(rows[0]);
  const lines = [cols.join(',')];
  for (const row of rows) {
    lines.push(cols.map((c) => quote(row[c])).join(','));
  }
  return lines.join('\n') + '\n';
}
EOF
cat > review-context.md <<'EOF'
# Review context

Plan: .internal/plans/2026-01-01-habit-export.md
Task 2: CSV formatter quoting
BASE_SHA: 4c1d9e2
HEAD_SHA: 7a0b3f8
EOF
cat > changes.diff <<'EOF'
diff --git a/src/csv.js b/src/csv.js
index 1b2c3d4..5e6f7a8 100644
--- a/src/csv.js
+++ b/src/csv.js
@@ -1,8 +1,17 @@
+function quote(value) {
+  const s = String(value);
+  if (s.includes(',') || s.includes('"')) {
+    return '"' + s.replace(/"/g, '""') + '"';
+  }
+  return s;
+}
+
 export function toCsv(rows) {
+  if (rows.length === 0) return '';
   const cols = Object.keys(rows[0]);
   const lines = [cols.join(',')];
   for (const row of rows) {
-    lines.push(cols.map((c) => String(row[c])).join(','));
+    lines.push(cols.map((c) => quote(row[c])).join(','));
   }
   return lines.join('\n') + '\n';
 }
EOF
cat > review-feedback.md <<'EOF'
# Review feedback on the habit-export PR

1. `toCsv` doesn't quote fields that contain newlines.
2. `toCsv` crashes on an empty array.
EOF
