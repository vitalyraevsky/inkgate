# /sdlc artifact protocol

Every role runs in its own agent session (`sdlc/run-role.sh`, on the CLI `sdlc/roles.conf` assigns it). Its launch prompt carries only the role, the mode, the ref (stage `<N>` or task `T<N>.<k>`) and the round. Everything else a role needs is in the files below, and everything it produces goes to a file: no role learns anything from another role's conversation.

## Durable artifacts (committed)

| File | Written by | Read by |
|---|---|---|
| `docs/plan.md` | orchestrator (the user-approved design and stages) | everyone |
| `docs/architecture.md` | architect (rule changes only after the user approves) | everyone |
| `docs/brd/stage-<N>.md` | orchestrator (step 0 grilling) | judge, architect, planner, plan-reviewer, architecture-reviewer, code-reviewer |
| `docs/architecture/stage-<N>.md` | architect | judge, planner, plan-reviewer, architecture-reviewer, tester, coder |
| `docs/tasks/stage-<N>.md` | planner | everyone after the plan gate |
| `docs/progress.md` | orchestrator | everyone |
| `docs/sdlc/<subject>/r<round>/user.md` | orchestrator (the user's answers and decisions for that round, the final check line at stage close) | every role of that subject from that round on |
| `AGENTS.md` | orchestrator | everyone (build, test and style rules) |

## Round artifacts (committed with the step)

One directory per reviewed subject, one subdirectory per round (`r1`, `r2`, …):

```
docs/sdlc/<subject>/r<round>/<role>.md
```

`<subject>` is `stage-<N>-brd`, `stage-<N>-design`, `stage-<N>-plan`, `stage-<N>-close` or the task id `T<N>.<k>`.

| Subject | Round files |
|---|---|
| `stage-<N>-brd` | `judge.md` |
| `stage-<N>-design` | `architect.md` (summary and answers to findings), `architecture-reviewer.md`, `judge.md` |
| `stage-<N>-plan` | `planner.md` (summary and answers), `plan-reviewer.md` |
| `T<N>.<k>` | `tester.md` (r1 only), `coder.md`, `architecture-reviewer.md`, `code-reviewer.md`, `bug-hunter.md`, `judge.md` |
| `stage-<N>-close` | `architect.md` (audit), `user.md` (check line), `judge.md` |

## Inputs by round

- Round 1: the durable artifacts of the stage and any `user.md` already in the round.
- Round `r` > 1: also every file of round `r-1` in the same subject. The author (architect, planner, coder) answers each finding of `r-1/judge.md` (or of the reviewer file when the subject has no judge) by its number in its own round file.

## File ownership

| Role | May write |
|---|---|
| architect | `docs/architecture/stage-<N>.md`, `docs/architecture.md` (approved rule changes only), own round file |
| planner | `docs/tasks/stage-<N>.md`, own round file |
| tester | `bridge/test/**`, `device/<crate>/tests/**`, test fixtures under those trees, minimal stubs in production code (listed in `tester.md`), own round file |
| coder | `bridge/src/**`, `device/<crate>/src/**`, build and config files (`package.json`, lockfiles, `tsconfig*.json`, `Cargo.toml`, `Cargo.lock`, `justfile`, `scripts/`, `Dockerfile`), own round file |
| reviewers, judge | own round file only |

Rust tests live in each crate's `tests/` directory (integration tests against the public API), never in `#[cfg(test)]` modules inside `src/`: that keeps tester and coder files apart.

## Rules

- A role writes only the files the ownership table gives it.
- A round file starts with the verdict block its role definition shows; the orchestrator reads only that block to decide the next step.
- The final chat reply of a role is one line: the path of its round file and the verdict.
