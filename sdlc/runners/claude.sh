#!/usr/bin/env bash
set -euo pipefail
args=(-p --output-format json --name "$SDLC_TITLE")
[[ -n $SDLC_MODEL ]] && args+=(--model "$SDLC_MODEL")
[[ -n $SDLC_EFFORT ]] && args+=(--effort "$SDLC_EFFORT")
if [[ -n $SDLC_RESUME ]]; then
  args+=(--resume "$SDLC_RESUME")
else
  args+=(--session-id "$(uuidgen | tr '[:upper:]' '[:lower:]')")
fi
status=0
claude "${args[@]}" $SDLC_ARGS < "$SDLC_PROMPT_FILE" > "$SDLC_LOG" || status=$?
jq -r '.session_id // empty' "$SDLC_LOG" > "$SDLC_SESSION_OUT" 2>/dev/null || true
jq -r '.result // empty' "$SDLC_LOG" 2>/dev/null || cat "$SDLC_LOG"
exit $status
