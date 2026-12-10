#!/usr/bin/env bash
set -uo pipefail
[[ $# -eq 2 ]] || { echo "usage: sdlc/review.sh <task id> <round>" >&2; exit 64; }
task=$1 round=$2
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/.."
mkdir -p "$here/runs"
pids=() roles=(architecture-reviewer code-reviewer bug-hunter)
for role in "${roles[@]}"; do
  "$here/run-role.sh" "$role" task "$task" "$round" > "$here/runs/$task.$role-r$round.out" 2>&1 &
  pids+=($!)
done
failed=0
for i in "${!roles[@]}"; do
  if wait "${pids[$i]}"; then echo "${roles[$i]}: done"; else echo "${roles[$i]}: FAILED (see sdlc/runs/$task.${roles[$i]}-r$round.out)"; failed=1; fi
  head -n 3 "docs/sdlc/$task/r$round/${roles[$i]}.md" 2>/dev/null
done
exit $failed
