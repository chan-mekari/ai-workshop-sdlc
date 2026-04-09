#!/usr/bin/env bash
# capture-test-results.sh — PostToolUse hook
# Appends test runner output to the audit log whenever a recognised test
# command is executed via run_in_terminal or bash.

set -euo pipefail

AUDIT_LOG=".github/hooks/audit.log"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Read PostToolUse event JSON from stdin.
INPUT=$(cat)

TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // ""' 2>/dev/null || echo "")

# Only process terminal / bash tool invocations.
if [[ "$TOOL_NAME" != "run_in_terminal" && "$TOOL_NAME" != "bash" ]]; then
  exit 0
fi

COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // ""' 2>/dev/null || echo "")

# Match recognised test runner patterns; skip everything else.
TEST_PATTERN='(go test|npm test|yarn test|vendor/bin/codecept|codecept run|pytest|make test)'
if ! echo "$COMMAND" | grep -qE "$TEST_PATTERN"; then
  exit 0
fi

OUTPUT=$(echo "$INPUT" | jq -r '.tool_response // ""' 2>/dev/null || echo "(no output captured)")

mkdir -p "$(dirname "$AUDIT_LOG")"

cat >> "$AUDIT_LOG" <<EOF

--- TEST RUN: $TIMESTAMP ---
Command : $COMMAND
Output  :
$OUTPUT
--- END TEST RUN ---
EOF

exit 0
