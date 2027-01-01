#!/usr/bin/env bash
# Plain-files fixture: a finished branch with three follow-ups, two with evidence. No git.
set -euo pipefail

mkdir -p src
cat > src/export.js <<'EOF'
export function toCsv(rows) {
  return rows.map((r) => r.join(',')).join('\n');
}
EOF
cat > follow-ups.txt <<'EOF'
Left over from the CSV export branch. Epic: hx-1

1. A field that holds a comma is not quoted, so the row gets an extra column.
   Seen: src/export.js:2 joins with a bare comma. Important.
2. An empty list of rows gives an empty file with no header line.
   Seen: src/export.js:2 returns an empty string for []. Minor.
3. Very large exports may run out of memory, as the whole text is built at once.
   Nobody has tried it. Minor.
EOF
