#!/usr/bin/env bash
# init-audit-log.sh — SessionStart hook
# Appends a session header to the audit log each time an agent session begins.

set -euo pipefail

AUDIT_LOG=".github/hooks/audit.log"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Read SessionStart event JSON from stdin; extract session_id if present.
INPUT=$(cat)
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"' 2>/dev/null || echo "unknown")

mkdir -p "$(dirname "$AUDIT_LOG")"

cat >> "$AUDIT_LOG" <<EOF

========================================
SESSION START: $TIMESTAMP
Session ID:    $SESSION_ID
========================================
EOF

exit 0
