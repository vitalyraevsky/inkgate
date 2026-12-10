#!/usr/bin/env bash
set -euo pipefail
args=(--format json --title "$SDLC_TITLE")
if [[ -n $SDLC_MODEL ]]; then
  args+=(-m "$SDLC_MODEL${SDLC_EFFORT:+#$SDLC_EFFORT}")
fi
[[ -n $SDLC_RESUME ]] && args+=(--session "$SDLC_RESUME")
status=0
opencode run "${args[@]}" $SDLC_ARGS "$(cat "$SDLC_PROMPT_FILE")" < /dev/null > "$SDLC_LOG" || status=$?
jq -r '.sessionID // .part.sessionID // empty' "$SDLC_LOG" 2>/dev/null | head -n 1 > "$SDLC_SESSION_OUT" || true
jq -r 'if .type == "text" then .part.text elif .type == "error" then "error: " + (.error.message // .error.data.message // (.error | tostring)) else empty end' "$SDLC_LOG" 2>/dev/null | tail -n 20 || tail -n 20 "$SDLC_LOG"
exit $status
