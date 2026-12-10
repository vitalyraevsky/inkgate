#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "usage: sdlc/run-role.sh <role> <mode> <subject> <round>" >&2
  echo "  e.g. sdlc/run-role.sh judge task T4f.38 1" >&2
  exit 64
}

[[ $# -eq 4 ]] || usage
role=$1 mode=$2 subject=$3 round=$4
[[ $round =~ ^[1-9][0-9]*$ ]] || usage

repo_root=$(git rev-parse --show-toplevel)
sdlc_dir="$repo_root/sdlc"
config="${SDLC_CONFIG:-$sdlc_dir/roles.conf}"
role_file="$sdlc_dir/roles/$role.md"
[[ -f $role_file ]] || { echo "unknown role: $role" >&2; exit 64; }

setting() {
  sed -n "s/^$1=//p" "$config" | tail -n 1 | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
}

runner=$(setting "$role.runner")
[[ -n $runner ]] || runner=$(setting default.runner)
runner_script="$sdlc_dir/runners/$runner.sh"
[[ -x $runner_script ]] || { echo "no runner '$runner' for role $role ($runner_script)" >&2; exit 78; }

runs_dir="$sdlc_dir/runs/$subject"
artifact="docs/sdlc/$subject/r$round/$role.md"
mkdir -p "$runs_dir" "$repo_root/$(dirname "$artifact")"

session_file="$runs_dir/$role.session"
resume=""
if [[ $role == coder && $round -gt 1 && -f $session_file ]]; then
  read -r saved_runner saved_id < "$session_file" || true
  [[ ${saved_runner:-} == "$runner" ]] && resume=${saved_id:-}
fi

prompt_file="$runs_dir/$role-r$round.prompt.md"
{
  cat "$role_file"
  printf '\n---\n\n# Launch\n\n'
  printf 'Role: %s. Mode: %s. Subject: %s. Round: %s.\n' "$role" "$mode" "$subject" "$round"
  printf 'Follow sdlc/protocol.md: read your inputs from the files it lists for this subject and round, and write your result to %s.\n' "$artifact"
  printf 'You run unattended: nobody answers questions, so record open questions in your round file.\n'
} > "$prompt_file"

session_out="$runs_dir/$role-r$round.session-id"
rm -f "$session_out"

export SDLC_MODEL=$(setting "$role.model")
export SDLC_EFFORT=$(setting "$role.effort")
export SDLC_ARGS=$(setting "runner.$runner.args")
export SDLC_PROMPT_FILE=$prompt_file
export SDLC_TITLE="sdlc $role $subject r$round"
export SDLC_RESUME=$resume
export SDLC_SESSION_OUT=$session_out
export SDLC_LOG="$runs_dir/$role-r$round.$runner.log"

cd "$repo_root"
echo "[$role $subject r$round] runner=$runner model=${SDLC_MODEL:-default}${resume:+ resume=$resume}"
status=0
"$runner_script" || status=$?

if [[ -s $session_out ]]; then
  printf '%s %s\n' "$runner" "$(cat "$session_out")" > "$session_file"
  echo "session: $runner $(cat "$session_out")"
fi
if [[ -f $artifact ]]; then
  echo "artifact: $artifact"
  head -n 3 "$artifact"
else
  echo "artifact missing: $artifact (log: $SDLC_LOG)" >&2
  [[ $status -ne 0 ]] || status=65
fi
exit $status
