# Stage 1 BRD: Bridge — OpenClaw adapter

## Goal

The bridge can connect to one or more OpenClaw gateways as a paired operator device and read the sessions and messages a reader will show, or send a message into a session. The bridge is a product for any OpenClaw owner, not only the author: it must work across gateway versions that speak the same wire protocol, and tell the owner clearly what is wrong when it cannot.

## Scope / Out of scope

**In scope**
- the `bridge/` TypeScript project, plugged into `scripts/check.sh`;
- the bridge config file;
- the backend-agnostic `Backend` interface, plus an OpenClaw implementation over `@openclaw/gateway-client`, which handles:
  - device identity, bootstrap and pairing with the gateway;
  - status and reconnect;
  - the version compatibility check;
  - sessions list, message history, full message and send;
- a minimal developer CLI for the live manual check.

**Out of scope (later stages)**
- the HTTP API and reader pairing (stage 2);
- markdown rendering and the shortening of prompts (stage 2);
- command templates (stage 2);
- Docker and TLS (stage 6);
- the Hermes adapter (stage 8);
- live streaming;
- approvals;
- attachments;
- creating new sessions;
- multi-tenant use: one bridge serves one owner.

## Requirements

### R1.1 Bridge project
- Behaviour: `bridge/` is a Node ≥ 22.19 TypeScript project (strict, ESM) with vitest. `npm --prefix bridge run check` runs type check, lint and tests, and `scripts/check.sh` runs it.
- Edge cases: a fresh clone with `npm ci` passes the check without network access to any gateway.
- Acceptance: `scripts/check.sh` exits 0 and prints the bridge section.

### R1.2 Configuration
- Behaviour: one config file, given by `--config` or env, with a default path the architect picks. It lists **backends**, each with:
  - `id`, unique;
  - `type`, `openclaw` for now;
  - gateway `url`;
  - a session filter, by default excluding kinds `recovered` and `heartbeat*`;
  - the optional bootstrap source settings (R1.3).

  One bridge serves one owner and may hold several backends (for example two OpenClaw gateways, later Hermes). A state directory holds per-backend secrets.
- Edge cases: missing file, invalid file, duplicate backend ids, unknown `type` and an unreachable `url` at startup. The first four stop startup with a message naming the problem. An unreachable URL does not stop startup (R1.4).
- Acceptance: tests cover each invalid case and its message; a valid two-backend config loads.

### R1.3 Gateway device identity and pairing
- Behaviour:
  - Each OpenClaw backend gets its own Ed25519 device identity, created on first use and stored in the state directory with `0600` permissions.
  - The first connect authenticates with the gateway's shared token (bootstrap) plus the signed device identity.
  - The bootstrap token comes from env first: `OPENCLAW_GATEWAY_TOKEN`, or a per-backend env name set in config. When env does not provide it, the bridge reads it from the local OpenClaw config: `~/.openclaw/openclaw.json` by default, with the path configurable.
  - The bridge requests `role: operator` with scopes `operator.read` and `operator.write` only.
  - On `PAIRING_REQUIRED`, the bridge logs the request id and the exact owner command (`openclaw devices approve <requestId>`), then retries per `recommendedNextStep`.
  - After approval it stores `hello-ok.auth.deviceToken` with its scopes and uses it for every later connect. The shared token is never written to disk or logs by the bridge.
- Edge cases:
  - no bootstrap token and no stored device token → status `unauthorized` with a message saying where the token is looked up;
  - the local OpenClaw config is missing or has another auth mode;
  - the stored device token is revoked or rotated → status `unauthorized`, then a fresh pairing on the next bootstrap;
  - a scope upgrade creates a new pending request;
  - state files with too-open permissions are re-secured or rejected (the architect decides which).
- Acceptance: tests against a fake gateway show the following.
  - The pairing-required path logs the request id and command.
  - After approval the device token is persisted and reused, and the shared token is absent from all state files and captured logs.
  - Revocation leads to `unauthorized`.
  - `manual:` against the live gateway, pairing is approved with `openclaw devices approve` and the bridge reaches `ready`.

### R1.4 Backend status and reconnect
- Behaviour:
  - Each backend exposes a status: `connecting`, `ready`, `pairing_required` (with request id), `unauthorized`, `incompatible` (with gateway and required versions) or `unavailable` (with last error).
  - The bridge always starts, whatever its backends' state, and reconnects with backoff.
  - A request to a backend that is not `ready` fails fast with a typed error carrying the status, without hanging.
- Edge cases:
  - the gateway restarts mid-request;
  - the socket closes with code 4000 (tick timeout);
  - reconnect storms;
  - a request in flight during a disconnect (rejected, not replayed).
- Acceptance: tests cover each status transition and fail-fast with no hanging promises; `manual:` stopping and starting the live gateway moves the status `ready → unavailable → ready`.

### R1.5 Protocol compatibility
- Behaviour:
  - The bridge negotiates gateway wire protocol v4.
  - It declares a **minimum supported gateway version**, derived from the `since` metadata in `protocol.schema.json` of every method and field it uses, and documents it in both READMEs.
  - The client SDK and the protocol package are pinned exactly in the lockfile to a recent stable release speaking v4.
  - A gateway that rejects the protocol, or is older than the minimum, gives status `incompatible` with both versions in the message.
- Edge cases: the gateway speaks v5 only; the gateway lacks one used method (an `unknown method` error at call time maps to `incompatible`, not a crash).
- Acceptance: tests show a protocol rejection and an unknown method mapping to `incompatible`; the README states the minimum version and how it was derived.

### R1.6 Sessions list
- Behaviour: `listSessions(backendId)` returns the sessions of **all agents** on the backend, minus the excluded kinds, newest activity first. Each item has:
  - a stable `key` and the `agentId`;
  - a human `title`: the gateway's display name or label when present, otherwise derived from the key, e.g. "Telegram · direct", "Automation: trade-report-night";
  - `kind`, `updatedAt` and `hasActiveRun`.
- Edge cases: zero sessions; hundreds of sessions (paging or a bounded limit); sessions without a title; unknown kinds, which are shown, not dropped.
- Acceptance: a fixture with recovered, heartbeat, cron, telegram, main, subagent and dashboard sessions returns all but recovered and heartbeat, correctly titled and ordered.

### R1.7 Message history
- Behaviour:
  - `history(backendId, sessionKey, cursor?, limit?)` returns display-normalized messages from `chat.history`, oldest to newest within a page, with an opaque cursor for older pages.
  - Each message has an `id`, a `role` (`user`, `assistant` or `system`; cron prompts arrive as `user`), the text, a timestamp, and `truncated: true` when the gateway returned a reference instead of the full text.
  - Tool calls are not included.
- Edge cases:
  - an empty session;
  - a stale or reset cursor, which falls back to the newest page and says so;
  - a message over the page budget (truncated reference);
  - multibyte text;
  - an unknown session key → a typed not-found error.
- Acceptance: tests cover each edge case on recorded fixtures.

### R1.8 Full message
- Behaviour: `message(backendId, sessionKey, messageId)` returns the full text through `chat.message.get`.
- Edge cases: the message is gone or oversized beyond the payload limit → a typed error.
- Acceptance: a truncated history entry is fetched in full in tests.

### R1.9 Send
- Behaviour:
  - `send(backendId, sessionKey, text, idempotencyKey)` submits through `chat.send` and resolves on acceptance, without waiting for the agent's answer.
  - The caller supplies the idempotency key, so retries of the same submission never run the agent twice.
  - Sending is allowed to any listed session.
- Edge cases: empty or whitespace text (rejected before the call); a retry with the same key; a backend that is not `ready`; the gateway rejecting the session.
- Acceptance: tests show the same key is sent on retry and empty text never reaches the gateway.

### R1.10 Developer CLI for manual checks
- Behaviour: `inkgate backend status`, `inkgate sessions [--backend]` and `inkgate history <sessionKey> [--backend]` print the status, the session list and the message texts to the terminal, using the same config and state as the bridge.
- Acceptance: `manual:` against the live gateway, all three commands print real data after pairing.

## Constraints

- Secrets: the identity key, the device token and the shared token never appear in logs, errors or the repository. State files are `0600`. Fixtures use fake values.
- Tests never touch a live gateway; a fake gateway replays recorded frames.
- The only coupling to OpenClaw is `@openclaw/gateway-client` and `@openclaw/gateway-protocol`, kept inside the OpenClaw adapter. The `Backend` interface must make sense for Hermes too.
- License: MIT. Dependencies with compatible licenses only.

## Decisions

- Which sessions are shown? → All except `recovered` and `heartbeat*`; the filter is configurable. (user)
- What is read inside a session? → Assistant answers in full, user/cron prompts briefly; tools hidden. The adapter marks roles, and the shortening happens in rendering (stage 2). (user; split across stages by the orchestrator)
- Where does the bootstrap token come from? → Env first, then the local `~/.openclaw/openclaw.json`. (user)
- Which gateway versions are supported? → Universal. The bridge is used by others too, so any gateway on wire v4 at or above a documented minimum version; the SDK is pinned in the lockfile. (user)
- Deployment model? → One owner per bridge, several backends per bridge. (user)
- What happens on backend failure? → The bridge keeps running and reports a per-backend status, with reconnect and fail-fast requests. (user)
- Where can messages be sent? → To any listed session; no new sessions in the MVP. (orchestrator's call)
- How is the live gateway checked before the HTTP API exists? → A small developer CLI. (orchestrator's call)
