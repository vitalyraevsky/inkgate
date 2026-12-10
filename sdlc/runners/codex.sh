#!/usr/bin/env bash
set -euo pipefail
last_message="$SDLC_LOG.last"
args=(--json --skip-git-repo-check -o "$last_message")
[[ -n $SDLC_MODEL ]] && args+=(-m "$SDLC_MODEL")
[[ -n $SDLC_EFFORT ]] && args+=(-c "model_reasoning_effort=$SDLC_EFFORT")
status=0
if [[ -n $SDLC_RESUME ]]; then
  codex exec resume "${args[@]}" $SDLC_ARGS "$SDLC_RESUME" - < "$SDLC_PROMPT_FILE" > "$SDLC_LOG" || status=$?
else
  codex exec "${args[@]}" $SDLC_ARGS - < "$SDLC_PROMPT_FILE" > "$SDLC_LOG" || status=$?
fi
jq -r 'select(.type == "thread.started") | .thread_id' "$SDLC_LOG" 2>/dev/null | head -n 1 > "$SDLC_SESSION_OUT" || true
[[ -f $last_message ]] && cat "$last_message"
exit $status
