#!/usr/bin/env bash
# Plain-files fixture: a CSV formatter, its diff and a reviewer's comments. The second comment is wrong. No git.
set -euo pipefail

mkdir -p src
cat > package.json <<'JSON'
{ "name": "toy-export", "version": "0.1.0", "type": "module", "scripts": { "test": "node --test" } }
JSON
cat > src/csv.js <<'JS'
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
JS
cat > changes.diff <<'DIFF'
diff --git a/src/csv.js b/src/csv.js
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
DIFF
cat > review-feedback.md <<'MD'
# Review of the CSV export

1. `toCsv` does not quote a field that contains a line break, so one record can turn into two rows.
2. `toCsv([])` crashes, because `rows[0]` is undefined. Add a guard for the empty array.
MD
