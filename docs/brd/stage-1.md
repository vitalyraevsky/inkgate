# Stage 1 BRD: Bridge — OpenClaw adapter

## Goal

The bridge can connect to one or more OpenClaw gateways as a paired operator device. Through them it reads the sessions and messages a reader will show, and it sends a message into a session. The bridge is a product for any OpenClaw owner, not only the author. It must therefore work with any gateway that speaks the same wire protocol and offers the methods it uses, and tell the owner clearly what is wrong when it cannot.

## Scope / Out of scope

**In scope**
- the `bridge/` TypeScript project, plugged into `scripts/check.sh`;
- the bridge config file;
- the backend-agnostic `Backend` interface, plus an OpenClaw implementation over `@openclaw/gateway-client`, which covers:
  - device identity, the shared-token first connect and pairing with the gateway;
  - status and reconnect;
  - the method compatibility check;
  - sessions list, message history, full message and send;
- a developer CLI for the live manual checks.

**Out of scope (later stages)**
- the HTTP API and reader pairing (stage 2);
- markdown rendering and the shortening of prompts (stage 2);
- command templates (stage 2);
- Docker and TLS termination (stage 6);
- the Hermes adapter (stage 8);
- live streaming and approvals;
- attachments;
- creating new sessions;
- gateway auth modes other than `token`;
- multi-tenant use: one bridge serves one owner.

## Terms

- **Shared token:** the gateway's `gateway.auth.token` (auth mode `token`), used for the first connect of a new device identity. This is not the protocol's `bootstrapToken`, which belongs to the setup-code flow and is not used here.
- **Device token:** `hello-ok.auth.deviceToken`, issued to the bridge's device identity after pairing. Every later connect uses it.
- **Loopback backend:** a backend whose URL host is `localhost`, `127.0.0.0/8` or `::1`.
- **Session type:** the third segment of an OpenClaw session key `agent:<agentId>:<type>[:…]`. On a real gateway these values occur: `main`, `telegram` (and other channel names), `cron`, `subagent`, `dashboard`, `recovered`, `heartbeat-recovered-<timestamp>`. A key that does not match the pattern has type `other`.

## Requirements

### R1.1 Bridge project
- Behaviour: `bridge/` is a Node ≥ 22.19 TypeScript project (strict, ESM) with vitest. `npm --prefix bridge run check` runs type check, lint and tests, and `scripts/check.sh` runs it.
- Edge cases: a fresh clone with `npm ci` passes the check without network access to any gateway.
- Acceptance:
  - [ ] `scripts/check.sh` exits 0 and prints the bridge section.
  - [ ] `npm ci && npm run check` in `bridge/` passes with no gateway running.

### R1.2 Configuration
- Behaviour:
  - One config file, chosen by `--config`, then the env variable, then a default path the architect picks.
  - It lists **backends**. One bridge serves one owner and may hold several (for example two OpenClaw gateways, later Hermes). Each backend has:
    - `id`, unique;
    - `type` (`openclaw`);
    - `url` (`ws://` or `wss://`);
    - `sessionFilter.exclude`, a list of glob patterns over the session type, defaulting to `["recovered", "heartbeat*"]`;
    - an optional `tokenEnv`, the name of an env variable holding this backend's shared token;
    - an optional `openclawConfigPath`, the local OpenClaw config used as a token source; it defaults to `~/.openclaw/openclaw.json` and applies only to loopback backends.
  - A state directory, with a default the architect picks and an override in config, holds per-backend secrets.
- Edge cases:
  - missing file, invalid file, duplicate ids, unknown `type`;
  - `ws://` to a non-loopback host, which is rejected because only `wss://` is allowed there (R1.3);
  - an empty `exclude` list, which shows every session.

  Each of these stops startup with a message naming the problem and the offending backend. A gateway that is unreachable at startup does not stop startup (R1.4).
- Acceptance:
  - [ ] Tests cover each listed edge case and its message.
  - [ ] A valid two-backend config with a custom filter and `tokenEnv` loads.
  - [ ] The default filter applies when `sessionFilter` is absent.

### R1.3 Gateway device identity, shared token and pairing
- Behaviour:
  - Each OpenClaw backend gets its own Ed25519 device identity. It is created on first use, exclusively (two processes starting together end with the same identity), and stored in the state directory with mode `0600`.
  - **Token sources for the first connect, in order:**
    1. the backend's `tokenEnv`, when set;
    2. `OPENCLAW_GATEWAY_TOKEN`, for loopback backends only;
    3. the local OpenClaw config's `gateway.auth.token`, for loopback backends only, when its `gateway.auth.mode` is `token` and the value is a literal string.

    A non-loopback backend never receives the global env token or the local file token.
  - The bridge connects with `role: operator` and the scopes `operator.read` and `operator.write`, nothing more. It uses a client identity for which the gateway creates a pairing record and issues a device token.
  - On `PAIRING_REQUIRED`, the backend status becomes `pairing_required` with the request id. The bridge logs the request id and the exact owner command (`openclaw devices approve <requestId>`) and retries per `recommendedNextStep`.
  - On a loopback gateway with default settings, the gateway approves silently and the bridge goes straight to `ready`.
  - After the first `hello-ok`, the bridge stores the device token with its scopes and uses it for every later connect. Token writes replace the file atomically and honour the SDK's `expectedToken` condition.
  - The shared token is never written to disk or logs by the bridge.
- Edge cases:
  - no token source and no stored device token → `unauthorized`, with a message listing the sources it looked at for that backend;
  - the local OpenClaw config is missing, unreadable, in another auth mode or holds a non-literal token → `unauthorized`, naming the cause;
  - the pairing request is rejected or expires → `unauthorized` with the gateway's reason;
  - the stored device token is rejected (revoked or rotated) → the bridge deletes it and makes **one** connect with the shared token when a source is available (which may lead to `pairing_required`), otherwise `unauthorized`;
  - a scope or role upgrade request → handled like a new pairing request;
  - state files with permissions wider than `0600` → the bridge tightens them to `0600` and logs it; when it cannot, the backend becomes `unauthorized`, naming the file.
- Acceptance:
  - [ ] Tests against a fake gateway cover every behaviour and edge case above, including the source order and the loopback-only rule.
  - [ ] Tests show only `operator.read` and `operator.write` are requested.
  - [ ] Tests show the identity file is `0600`.
  - [ ] Tests show the shared token never appears in state files or captured logs.
  - [ ] `manual:` default gateway settings — the first `inkgate backend status --watch` reaches `ready` without approval, and the device token is stored.
  - [ ] `manual:` with `gateway.nodes.pairing.autoApproveLocal: false` and a fresh state directory, `--watch` prints the request id and the approve command; after `openclaw devices approve <requestId>` it reaches `ready`.

### R1.4 Backend status and reconnect
- Behaviour: every backend has exactly one status at a time:

  | Status | Meaning |
  |---|---|
  | `connecting` | a connect attempt is in progress, or the next one is scheduled after backoff, with no failure yet since the last `ready` |
  | `ready` | `hello-ok` received; requests are served |
  | `pairing_required` | waiting for owner approval; carries the request id |
  | `unauthorized` | credentials or permission problem the bridge cannot fix itself; carries the cause; reconnecting stops until the process restarts, and the message says so |
  | `incompatible` | the gateway rejected protocol v4, or lacks a required method at connect; carries what is missing |
  | `unavailable` | the transport failed or the gateway is unreachable; carries the last error; reconnecting continues |

  Transitions:

  | From | Event | To |
  |---|---|---|
  | (start) | backend configured | `connecting` |
  | `connecting` | `hello-ok` with all required methods | `ready` |
  | `connecting` | `PAIRING_REQUIRED` | `pairing_required` |
  | `connecting` | protocol rejected / required method missing | `incompatible` |
  | `connecting` | no token source, rejected credentials after the single retry, `AUTH_SCOPE_MISMATCH`, `OPERATOR_ACCESS_DENIED`, other auth mode | `unauthorized` |
  | `connecting` | transport error / timeout | `unavailable` |
  | `unavailable` | backoff elapsed | `connecting` |
  | `pairing_required` | approved (retry succeeds) | `ready` |
  | `pairing_required` | rejected or expired | `unauthorized` |
  | `ready` | socket closed, tick timeout (code 4000), gateway restart | `unavailable` |
  | `ready` | device token rejected on reconnect | `connecting` (single shared-token retry, R1.3) |

  `incompatible` and `unauthorized` are terminal until restart.

  - At most one connect attempt per backend runs at a time. Backoff follows the SDK: 1 s growing to 30 s, with jitter.
  - The bridge process (in stage 1, any CLI command) always starts, whatever its backends' state.
  - A request to a backend that is not `ready` fails at once with a typed error carrying the status.
  - A request in flight during a disconnect is rejected with a typed error and not replayed.
- Edge cases:
  - a gateway restart mid-request;
  - code 4000;
  - a burst of disconnects, which still never leaves more than one attempt in flight.
- Acceptance:
  - [ ] Tests cover every row of the transition table.
  - [ ] Tests show fail-fast for each non-`ready` status and no promise left pending after a disconnect.
  - [ ] Tests show never more than one concurrent connect attempt.
  - [ ] `manual:` `inkgate backend status --watch` prints `ready → unavailable → connecting → ready` while the live gateway is stopped and started.

### R1.5 Protocol compatibility
- Behaviour:
  - The bridge negotiates wire protocol v4.
  - Compatibility is decided by **methods, not versions**. At connect, every method the adapter uses (`sessions.list`, `chat.history`, `chat.message.get`, `chat.send`, plus any the design adds) must be listed in `hello-ok.features.methods`; otherwise the status is `incompatible`, naming the missing methods.
  - The bridge does not compare gateway version numbers. It logs `server.version` for diagnostics.
  - An `unknown method` error at call time fails that call only, with a typed error, and leaves the status alone.
  - The SDK and protocol packages are pinned exactly in the lockfile to a recent stable release that speaks v4.
  - Both READMEs state "tested with OpenClaw gateway 2026.11.11, protocol v4" and the list of required methods.
- Edge cases:
  - a gateway that rejects protocol v4 (for example v5-only) → `incompatible`;
  - a gateway without `chat.message.get` → `incompatible`, naming it;
  - an unparseable or missing `server.version` → logged as such, no effect on status.
- Acceptance:
  - [ ] Tests cover each listed edge case and the call-time `unknown method` rule.
  - [ ] `README.md` and `README.ru.md` state the tested version, the protocol and the required methods.

### R1.6 Sessions list
- Behaviour:
  - `listSessions(backendId)` returns one bounded page: the 200 newest sessions by activity across **all agents** of the backend, after the session filter, with `hasMore` set when more matched.
  - Each item has:
    - `key` and `agentId`;
    - `type`, the session type;
    - `title`: the gateway's display name or label when present, otherwise derived from type and key (e.g. "Telegram · group", "Main");
    - `updatedAt`, `hasActiveRun` (false when the gateway omits it) and `lastPreview`, a short text preview of the last message, empty when there is none.
- Edge cases:
  - zero sessions;
  - more than 200 sessions;
  - sessions without a title;
  - unknown session types, which are shown, not dropped;
  - keys that do not match the pattern, which get type `other`.
- Acceptance:
  - [ ] A fixture with `recovered`, `heartbeat-recovered-…`, `cron`, `telegram`, `main`, `subagent`, `dashboard` and a malformed key returns everything but `recovered` and `heartbeat*`, correctly typed, titled and ordered.
  - [ ] Tests show `hasMore` at 201 sessions.

### R1.7 Message history
- Behaviour:
  - `history(backendId, sessionKey, cursor?, limit?)` returns display-normalized messages from `chat.history`, oldest to newest within a page. `limit` defaults to 50, with a maximum of 200.
  - It returns an opaque cursor for older messages, absent at the start of history.
  - Each message has an `id`, a `role` (`user`, `assistant` or `system`; cron prompts arrive as `user`), the text, a timestamp, and `truncated: true` when the gateway returned a reference instead of the full text.
  - Tool calls, messages with no text left after normalization, and roles outside the three are dropped.
  - The adapter follows older cursors past pages that end up empty, so an empty result always means the start of history.
  - A stale or reset cursor falls back to the newest page and sets `cursorReset: true`.
- Edge cases:
  - an empty session;
  - a stale or reset cursor;
  - a page made only of tool calls;
  - a message over the page budget (truncated reference);
  - multibyte text;
  - `limit` outside 1–200, which is rejected with a typed error;
  - an unknown or filtered-out session key → a typed not-found error (R1.11).
- Acceptance:
  - [ ] Tests cover each edge case on hand-written fixtures (R1.12).

### R1.8 Full message
- Behaviour: `message(backendId, sessionKey, messageId)` returns the full text through `chat.message.get`.
- Edge cases:
  - the message is gone;
  - the message exceeds the payload limit;
  - the session is filtered out.

  Each gives a typed error.
- Acceptance:
  - [ ] A truncated history entry is fetched in full in tests.
  - [ ] Each edge case gives its typed error.
  - [ ] `manual:` `inkgate message <sessionKey> <messageId>` prints a real full message.

### R1.9 Send
- Behaviour:
  - `send(backendId, sessionKey, text, idempotencyKey)` submits through `chat.send` and resolves on acceptance, without waiting for the agent's answer.
  - Command interpretation is suppressed (`suppressCommandInterpretation`), so text starting with `/` is sent as plain text and cannot change gateway config.
  - `deliver` is not set, so the answer stays in the session and is not pushed to the session's channel (for example Telegram).
  - No `queueMode` is passed, so the session's stored mode applies and a send never interrupts a running turn.
  - The caller supplies the idempotency key. A retry with the same key and the same text does not start a second turn, within the same session and while the gateway retains the submission.
- Edge cases:
  - empty or whitespace text, rejected before the call;
  - a retry with the same key;
  - the same key with different text → a typed conflict error (`chat-request-conflict`);
  - a session with an active run;
  - a backend that is not `ready`;
  - an unknown or filtered-out session → a typed not-found error;
  - the gateway rejecting the send.
- Acceptance:
  - [ ] Tests show the same key on retry, the conflict error, that empty text never reaches the gateway, and that `suppressCommandInterpretation` is set while `deliver` and `queueMode` are absent.
  - [ ] `manual:` `inkgate send agent:main:main "<text>"` is accepted, and the agent's answer shows up in `inkgate history agent:main:main`.

### R1.10 Developer CLI
- Behaviour: the CLI uses the same config and state as the bridge, and has these commands:
  - `inkgate backend status [--backend <id>] [--watch]`;
  - `inkgate sessions [--backend <id>]`;
  - `inkgate history <sessionKey> [--backend <id>] [--limit <n>]`;
  - `inkgate message <sessionKey> <messageId> [--backend <id>]`;
  - `inkgate send <sessionKey> <text> [--backend <id>]`.

  Rules:
  - `--watch` prints every status change of the backend with a timestamp until interrupted. It is the process that waits through pairing.
  - Every other command waits for the first settled status (anything but `connecting`) up to a timeout (default 15 s, overridable), then:
    - runs, when the status is `ready`;
    - otherwise prints the status and its message and exits non-zero.
  - `--backend` is required when the config has more than one backend.
  - `send` generates its idempotency key.
- Edge cases:
  - `--backend` missing with several backends;
  - an unknown backend id;
  - an unknown or filtered-out session;
  - a timeout while `connecting`.

  Each prints a clear error and exits non-zero, with distinct exit codes for usage errors and backend-not-ready.
- Acceptance:
  - [ ] Tests cover each edge case and the exit codes.
  - [ ] The `manual:` checks in R1.3, R1.4, R1.8 and R1.9, plus `inkgate sessions` and `inkgate history` printing real data.

### R1.11 Session filter reach
- Behaviour: the session filter applies to all four operations. `history`, `message` and `send` on a filtered-out session return the same typed not-found error as on an unknown key, so the bridge never reveals that an excluded session exists.
- Acceptance:
  - [ ] Tests show the same error for an excluded and an unknown key in all three operations.

### R1.12 Test fixtures
- Behaviour:
  - Gateway fixtures are hand-written, use obviously fake values, and are validated in tests against the validators of `@openclaw/gateway-protocol`.
  - Nothing is recorded from a live gateway.
  - The fake gateway is a local `ws` server in the tests.
- Acceptance:
  - [ ] A test validates every fixture against the protocol package.
  - [ ] No fixture contains a value from the owner's gateway.

## Constraints

- Secrets: the identity key, the device token and the shared token never appear in logs, errors, CLI output or the repository. State files are `0600`. Fixtures use fake values.
- Tests never touch a live gateway.
- The only coupling to OpenClaw is `@openclaw/gateway-client` and `@openclaw/gateway-protocol`, kept inside the OpenClaw adapter. The `Backend` interface must make sense for Hermes too.
- Shared tokens and plain `ws://` are limited to loopback (R1.2, R1.3).
- License: MIT. Dependencies with compatible licenses only.

## Decisions

Round 1 (user unless marked):
- Which sessions are shown? → All except `recovered` and `heartbeat*`, configurable.
- What is read inside a session? → Assistant answers in full, user/cron prompts briefly, tools hidden. The adapter marks roles; the shortening happens in rendering (stage 2, orchestrator's split).
- Where does the shared token come from? → Env first, then the local `~/.openclaw/openclaw.json`.
- Which gateways are supported? → Universal: the bridge is meant for other owners too.
- Deployment model? → One owner per bridge, several backends.
- What happens on backend failure? → The bridge keeps running and reports a per-backend status.
- Where can messages be sent? → To any listed session; no new sessions in the MVP (orchestrator).
- How is the live gateway checked before the HTTP API exists? → A developer CLI (orchestrator).

Round 2, answers to the judge (`docs/sdlc/stage-1-brd/r1/judge.md`), all by the user:
- Q1 What is a session's `kind`? → The session type is the third key segment, and the filter takes glob patterns over it, exclude-only. Grounded in real keys from the owner's gateway (orchestrator).
- Q2 How is compatibility decided? → By the presence of the required methods in `hello-ok.features.methods`, with no version comparison; the README states the tested version. The user chose this over the judge's derived minimum.
- Q3 How is pairing checked by hand? → Both paths: silent local approval, and explicit approval with `autoApproveLocal: false`.
- Q4 How does the CLI show status over time? → `status --watch` plus strict one-shot commands with timeouts and exit codes.
- Q5 Where may shared tokens and `ws://` go? → Shared-token sources and `ws://` are limited to loopback; any other backend needs its own `tokenEnv` and `wss://`.
- Q6 Which auth modes and failures? → Auth mode `token` only. Other modes, rejection and expiry give `unauthorized`. A rejected device token is deleted, followed by one shared-token retry. `unauthorized` is terminal until restart.
- Q7 How big is the sessions list? → One page of 200 with `hasMore`; `lastPreview` is included now.
- Q8 Where does the filter apply? → To all operations; an excluded key looks like an unknown one.
- Q9 How does `send` behave? → Commands suppressed, no `deliver`, no `queueMode`, a conflict error on key reuse, and the guarantee worded as the gateway's.
- Q10 History defaults? → `limit` 50/200, `cursorReset`, empty pages followed through, empty and unknown-role messages dropped.
- Q11 Status transitions? → The transition table above. `AUTH_SCOPE_MISMATCH` and `OPERATOR_ACCESS_DENIED` give `unauthorized`. One connect attempt at a time, with SDK backoff.
- Q12 Fixtures and live checks? → Hand-written fixtures validated by the protocol package. Live `message` and `send` checks through the CLI, with send going to `agent:main:main`.
- Q13 Differences from the plan? → The config file moves to stage 1 (templates stay in stage 2). The plan's backend-mode fallback is dropped because it yields no device token. `docs/plan.md` is updated.
- Q14 Missing acceptance criteria? → Added for every listed edge case.
- Q15 Two processes on one state directory? → Exclusive identity creation and atomic token writes with `expectedToken`.
