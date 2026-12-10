#!/usr/bin/env bash
set -euo pipefail
args=(-p --output-format json)
[[ -n $SDLC_MODEL ]] && args+=(--model "$SDLC_MODEL")
[[ -n $SDLC_RESUME ]] && args+=(--resume "$SDLC_RESUME")
status=0
cursor-agent "${args[@]}" $SDLC_ARGS "$(cat "$SDLC_PROMPT_FILE")" < /dev/null > "$SDLC_LOG" || status=$?
jq -r '.session_id // empty' "$SDLC_LOG" > "$SDLC_SESSION_OUT" 2>/dev/null || true
jq -r '.result // empty' "$SDLC_LOG" 2>/dev/null || cat "$SDLC_LOG"
exit $status
