# inkgate plan

The approved design and stages. This is the source of truth for scope in the /sdlc cycle (`sdlc/orchestrator.md`). Changes need the user's approval.

## Intent

The user wants to read the results of their AI agents (reports, research, long answers) calmly on a PocketBook InkPad 4 instead of a phone or Telegram. The reader is mostly for reading; input stays minimal (command templates, short text). The OpenClaw gateway comes first, Hermes later.

## Decisions (by the user)

- Use case: a **results reader** with minimal input.
- Approach: a **bridge** next to the gateway and a **thin reader app**. The bridge handles the gateway protocol (handshake, signed device identity, pairing) through the official `@openclaw/gateway-client`. The reader talks plain HTTP/JSON to the bridge. Hermes becomes a second bridge adapter, with no change on the reader.
- Reader stack: **Rust + simmsb/inkview-rs** (+ `inkview-slint` for screens). The desktop emulator ihrfv/inkview-rs-emu is used for UI checks.
- Connection **profiles** on the reader: home network (bridge on the Mac in the LAN) or a remote server (bridge on a VPS over HTTPS).
- Reader pairing works **like OpenClaw's Telegram pairing**: no token is typed on the reader. The reader shows a code, and the owner approves it on the bridge host.
- Repository `vitalyraevsky/inkgate`, MIT license, README in English and Russian.
- Process: /sdlc with separate role sessions, three reviewers, and acceptance by a judge on the fable model. Commit every change, and commits carry no assistant attribution.

Considered and not chosen:
- An OPDS/EPUB feed only. It is the fastest route but has no input; it stays as an optional stage.
- A standalone C client on the reader doing WS, Ed25519 and TLS on the device. It is the most fragile option, and Hermes would need a second protocol in C.

## Goals, non-goals, anti-goals

- **Goals:**
  - sessions and agents list;
  - paged reading of answers with font and size choice;
  - full long answers;
  - sending command templates;
  - several connection profiles.
- **Non-goals (MVP):**
  - live token streaming;
  - attachments and images;
  - approvals and agent management;
  - Hermes.
- **Anti-goals:**
  - flicker and full-screen refresh on every change;
  - the gateway token on the reader;
  - a gateway exposed without auth.

## Facts from the OpenClaw docs

The docs live at `$(npm root -g)/openclaw/docs/gateway/protocol/` (local OpenClaw 2026.11.11, gateway on `loopback:18789`).

- The transport is WebSocket with JSON text frames, and the first frame is `connect`. The handshake signs a challenge nonce with the device identity. Payload limits come from `hello-ok.policy`, and `permessage-deflate` is offered.
- Reading uses three methods:
  - `sessions.list`;
  - `chat.history`, which is display-normalized, with `deltaCursor` catch-up and a 512 KiB page budget, and returns oversized rows as references;
  - `chat.message.get`, which returns a full single message.
- Sending uses `chat.send` with an `idempotencyKey`.
- Pairing: `openclaw devices list` → `openclaw devices approve <requestId>`. After that, `hello-ok.auth.deviceToken` is the reusable credential.

## Architecture

```
inkgate/
  bridge/                 Node 22, TypeScript, Fastify, vitest
    src/adapters/types.ts       Backend interface: listSessions, history, message, send
    src/adapters/openclaw/      @openclaw/gateway-client
    src/render/                 markdown -> blocks (heading, para, list, code, quote)
    src/http/                   /v1 API, bearer auth, reader pairing
    src/cli/                    inkgate devices list|approve|revoke
    Dockerfile                  remote deployment behind TLS
  device/                 Rust workspace
    inkgate-core/               API client (ureq + rustls + webpki-roots), serde models, profiles, pagination/layout
    inkgate-app/                inkview + inkview-slint screens: Profiles, Pairing, Sessions, Reader, Templates
```

### Auth: two independent links

- **Bridge ↔ OpenClaw:** the bridge generates an Ed25519 identity and connects. The owner approves it once on the gateway host. The bridge stores its `deviceToken` with the operator read and write scopes in `bridge/data/` (`0600`) and reconnects on its own. (The backend-mode fallback with the shared token was dropped in the stage 1 BRD: it yields no device token.)
- **Reader ↔ bridge:**
  1. `POST /v1/pair/start {deviceName}` returns `{requestId, code, pollSecret}`. The reader shows the code.
  2. On the bridge host, `inkgate devices approve <code>` approves it. Approval happens through the CLI only, never through the API.
  3. `POST /v1/pair/poll {requestId, pollSecret}` returns a 256-bit token.
  4. The bridge stores only the SHA-256 of the token, the name and `lastSeen`.

  A pending request expires after 5 minutes. `pair/start` is rate-limited. Remote profiles require `https://`; LAN profiles may use `http://` and show a warning. Optional later additions: mDNS `_inkgate._tcp` discovery in the LAN, and approval through an OpenClaw/Telegram message.

### Bridge HTTP API v1

All endpoints need the bearer token except `/v1/pair/*` and `/healthz`.

- `GET /v1/backends` → `[{id, status}]`
- `GET /v1/sessions?backend=` → `[{key, agentId, title, updatedAt, hasActiveRun, lastPreview}]`
- `GET /v1/sessions/:key/messages?cursor=&limit=` → blocks with role marks, `nextCursor`, and `truncated`/`id` for oversized messages
- `GET /v1/messages/:id?session=` → full text
- `POST /v1/sessions/:key/send {templateId | text}` → `{accepted}`
- `GET /v1/templates`
- `GET /healthz`

### Reader app

- Profiles live in `/mnt/ext1/system/config/inkgate.json`.
- The reader does its own paged block rendering. Pages turn with the hardware keys and edge taps. Partial refresh is used, with a full refresh every N pages.
- HTTPS goes through rustls with bundled roots, so the reader does not depend on the firmware's OpenSSL.
- The build output `inkgate.app` goes to `applications/` on the reader.

## Stages

| # | Title | Scope |
|---|---|---|
| 0 | Repository and process | git, license, READMEs, gitignore, /sdlc roles and runners, AGENTS.md, plan, ledger, `scripts/check.sh` |
| 1 | Bridge: OpenClaw adapter | bridge skeleton (TS, check script), config file, `Backend` interface, OpenClaw adapter over `@openclaw/gateway-client`: identity and pairing with the gateway, `listSessions`, `history`, `message`, `send`; fake-gateway tests; manual live check |
| 2 | Bridge: render, API, reader pairing | markdown → blocks, HTTP API v1, reader pairing and device store, `inkgate devices` CLI, templates |
| 3 | Device toolchain spike | Rust workspace, cross build for armv7 gnueabi 2.23 (Nix/devenv or Docker), hello-world on the InkPad 4 and in the emulator; fallback from slint to inkview-eg if needed |
| 4 | Device core | `inkgate-core`: API client against a mock server, models, profiles, pagination and layout |
| 5 | Device UI | Profiles → Pairing → Sessions → Reader → Templates; emulator screenshots; manual check on the InkPad 4 |
| 6 | Remote mode | bridge Dockerfile, Caddy example, HTTPS from the reader |
| 7 | OPDS/EPUB feed (optional) | an OPDS catalog of results from the bridge |
| 8 | Hermes adapter | a separate brainstorm → plan cycle |

## Verification

- `scripts/check.sh` is green.
- Live checks:
  - the bridge next to the gateway: `curl -H "Authorization: Bearer …" localhost:8787/v1/sessions` returns real sessions;
  - on the InkPad 4: both profiles work, long answers page cleanly, and a sent template produces a new answer.
