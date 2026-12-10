#!/usr/bin/env bash
set -euo pipefail
session_id=$(uuidgen | tr '[:upper:]' '[:lower:]')
args=(-o json --session-id "$session_id" -p "Carry out the instructions above.")
[[ -n $SDLC_MODEL ]] && args+=(-m "$SDLC_MODEL")
status=0
GEMINI_CLI_TRUST_WORKSPACE=true gemini "${args[@]}" $SDLC_ARGS < "$SDLC_PROMPT_FILE" > "$SDLC_LOG" || status=$?
echo "$session_id" > "$SDLC_SESSION_OUT"
jq -r '.response // empty' "$SDLC_LOG" 2>/dev/null || cat "$SDLC_LOG"
exit $status
