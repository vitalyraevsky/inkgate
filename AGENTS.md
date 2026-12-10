# AGENTS.md

Rules for every agent working on inkgate, human or AI. The development cycle is in `sdlc/orchestrator.md`; the artifact and file-ownership protocol is in `sdlc/protocol.md`.

## What this is

inkgate lets you read AI agents' results on a PocketBook e-reader (InkPad 4 first). It has two parts. They are coupled only through the bridge HTTP API (`/v1/...`).

- `bridge/` is a Node 22 / TypeScript service next to the agent gateway. It speaks the OpenClaw gateway protocol through `@openclaw/gateway-client`, with Hermes to follow as a second adapter. It renders agent output into page-friendly text blocks, serves a JSON API to readers and pairs readers by code.
- `device/` is a Rust workspace. `inkgate-core` holds the API client, models, profiles, pagination and layout; it is pure Rust and testable on the host. `inkgate-app` holds the screens, built on `inkview` and `inkview-slint` (simmsb/inkview-rs) and cross-compiled for `armv7-unknown-linux-gnueabi.2.23`.

Scope and stages: `docs/plan.md`. Progress: `docs/progress.md`.

## Check

```sh
scripts/check.sh
```

This is the single source of truth for "green". It runs:
- `npm --prefix bridge run check`: type check, lint, vitest;
- for `device/`: `cargo fmt --check`, `cargo clippy -D warnings` and `cargo test` on `inkgate-core`.

The parts it runs appear as they come into existence. When a stage adds a new check, it goes into this script.

## Code style

- No comments in code or tests. Names carry intent; reasons go in the commit message or the task's round file.
- TypeScript: `strict`, no `any` without a reason in the round file, ESM.
- Rust: no `unwrap()`/`expect()` on paths that handle external input; errors are typed.
- Dependencies are pinned and lockfiles committed. Add a dependency only when the task or design calls for it.

## Secrets

The gateway identity key, the gateway device token, reader tokens, pairing secrets and the gateway shared token stay out of the repository, logs, error messages and HTTP responses. The one exception is the pairing response that hands a reader its own token. Bridge state lives in `bridge/data/` (git-ignored, files `0600`). Test fixtures use obviously fake values.

## Live systems

Tests never touch the live gateway or a real reader. Checks against the live OpenClaw gateway (`ws://127.0.0.1:18789`) and the InkPad 4 are `manual:` acceptance criteria that the user runs.

## Commits

- One change, one commit, by path (`git add <paths>`, never `-A`).
- Format: `<type>(<task id | stage N | sdlc>): <what>`, where `<type>` is `test`, `feat`, `build`, `fix`, `docs` or `chore`.
- The repository owner is the only author. No `Co-Authored-By` trailer, no "Generated with" line, and no other mention of an assistant or agent, in commits or in PR descriptions.
- Push only when the user asks.
