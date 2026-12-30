#!/bin/bash
# PreToolUse hook for Edit|Write|NotebookEdit. Usage: path-guard.sh <role>
# Allows a write only when the target path is inside the role's prefixes in path-guard.table.
# Defence in depth: the permission rules in .claude/settings.json are the primary barrier.
role="${1:-}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="${CLAUDE_PROJECT_DIR:-$(cd "$here/../.." && pwd)}"
exec python3 -c '
import json, os, sys
role, table, root = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    data = json.load(sys.stdin)
except Exception:
    print("path-guard: unreadable hook input, blocking", file=sys.stderr); sys.exit(2)
ti = data.get("tool_input", {}) or {}
path = ti.get("file_path") or ti.get("notebook_path") or ""
if not path:
    sys.exit(0)
prefixes = []
for line in open(table, encoding="utf-8"):
    if line.startswith("#") or "\t" not in line:
        continue
    r, p = line.rstrip("\n").split("\t", 1)
    if r == role:
        prefixes = p.split()
if not prefixes:
    print("path-guard: no row for role %r in path-guard.table, blocking" % role, file=sys.stderr); sys.exit(2)
rel = os.path.relpath(os.path.realpath(os.path.join(root, path)) if not os.path.isabs(path) else os.path.realpath(path), os.path.realpath(root))
for p in prefixes:
    if (p.endswith("/") and (rel + "/").startswith(p)) or rel == p:
        sys.exit(0)
print("path-guard: role %s may not write %s (allowed: %s). Ask the main session." % (role, rel, " ".join(prefixes)), file=sys.stderr)
sys.exit(2)
' "$role" "$here/path-guard.table" "$root"
