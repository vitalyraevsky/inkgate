---
name: sdlc
description: Orchestrate inkgate development stage by stage — BRD grilling, then architect, planner, tester, coder, three reviewers and a fable judge for acceptance, each run as its own agent session that exchanges artifacts only through files.
disable-model-invocation: true
argument-hint: "[stage number | continue]"
---

Read `sdlc/orchestrator.md` and follow it with the argument `$ARGUMENTS`. In Claude Code: ask the user with AskUserQuestion during the BRD step, and launch each `sdlc/run-role.sh` / `sdlc/review.sh` through Bash with `run_in_background: true`, then wait for its completion notice.
