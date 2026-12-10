# Runners

A runner adapts one agent CLI to the /sdlc launch contract. `sdlc/run-role.sh` calls `sdlc/runners/<name>.sh` from the repository root with this environment:

| Variable | Meaning |
|---|---|
| `SDLC_PROMPT_FILE` | the full prompt: role definition plus the launch block |
| `SDLC_MODEL` | model in the CLI's own format; empty means the CLI's default |
| `SDLC_EFFORT` | optional effort or variant; a runner without such a knob ignores it |
| `SDLC_ARGS` | extra flags from `runner.<name>.args` in `sdlc/roles.conf` (word-split) |
| `SDLC_TITLE` | a session title, when the CLI supports one |
| `SDLC_RESUME` | a session id to continue (coder fix rounds); empty means a new session |
| `SDLC_SESSION_OUT` | file to write the session id into, when the CLI reports one |
| `SDLC_LOG` | file for the CLI's raw output |

The runner runs the session to completion unattended, writes the raw output to `SDLC_LOG`, prints the agent's final message, and exits with the CLI's status. The role's result is its round file, not the output; `run-role.sh` checks that the file exists.

A runner that cannot resume ignores `SDLC_RESUME` and starts fresh: every input a role needs is in files, so resuming only saves tokens.

Adding a CLI: write `sdlc/runners/<name>.sh` against this contract, make it executable, add `runner.<name>.args` to `sdlc/roles.conf`, and set `<role>.runner=<name>` for the roles that should use it.
