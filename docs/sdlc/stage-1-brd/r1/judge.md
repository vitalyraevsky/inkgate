JUDGE: brd stage-1
VERDICT: REJECT
Findings (most severe first):
1. NEW `docs/brd/stage-1.md:43,92-97` (R1.2, R1.6) — the session `kind` the filter and the fixture rely on is undefined — the wire `kind` is `direct | group | global | unknown`; `recovered` appears nowhere in the protocol schema or the local docs — define the bridge's `kind` and the filter syntax (Q1).
2. NEW `docs/brd/stage-1.md:85,87-89` (R1.5) — the minimum gateway version cannot be derived the way the BRD prescribes — `since` exists only per method, never per field, and the five methods used all read `<=2026.7`; `hasActiveRun` is not in the schema at all — restate the derivation and the unknown-method rule (Q2).
3. NEW `docs/brd/stage-1.md:56,68` (R1.3) — the manual pairing criterion cannot be observed on the user's gateway — a loopback gateway approves first-time pairing silently by default — restate the manual check (Q3).
4. NEW `docs/brd/stage-1.md:80,125-127` (R1.4, R1.10) — `ready → unavailable → ready` is not observable with a one-shot CLI, and stage 1 has no long-running bridge process; R1.10 states no failure behaviour at all — define a watching mode and the CLI's edge cases (Q4).
5. NEW `docs/brd/stage-1.md:46,54` (R1.2, R1.3) — with several backends, the global env token and the local `openclaw.json` token go to every backend, including a remote one, and a `ws://` URL to a non-loopback host carries them unencrypted — bind token sources and plaintext `ws://` to loopback (Q5).
6. NEW `docs/brd/stage-1.md:56,59-62` (R1.3) — four cases have no outcome: another auth mode or a missing local config; a pairing request that is rejected or expires; how a backend leaves `unauthorized`; what "a fresh pairing on the next bootstrap" does and when — state each (Q6).
7. NEW `docs/brd/stage-1.md:92-96` (R1.6) — "paging or a bounded limit" names two behaviours and the signature has neither; the plan's `lastPreview` is missing from the session item — choose one and settle `lastPreview` (Q7).
8. NEW `docs/brd/stage-1.md:101,113,119-121` (R1.7–R1.9) — nothing says whether `history`, `message` and `send` accept a session the filter excludes; "sending is allowed to any listed session" implies a check no requirement or test covers — state the rule (Q8).
9. NEW `docs/brd/stage-1.md:119-123` (R1.9) — `send` has no stated behaviour for a session with an active run, a reused key with different text, text starting with `/`, or delivery of the answer to the session's channel; "never run the agent twice" is stronger than the gateway's guarantee — decide each (Q9).
10. NEW `docs/brd/stage-1.md:101-109` (R1.7) — unstated: the default and maximum `limit`; how a cursor fallback "says so"; an empty page that still has older pages; messages left with no text; roles outside the three — state each (Q10).
11. NEW `docs/brd/stage-1.md:72-80` (R1.4) — "tests cover each status transition" is not binary without a transition list; "reconnect storms" has no stated bound; `AUTH_SCOPE_MISMATCH` and `OPERATOR_ACCESS_DENIED` map to no status — list the transitions and the bound (Q11).
12. NEW `docs/brd/stage-1.md:110,132` (R1.7, Constraints) — "recorded frames" have no source: roles may not touch the live gateway, and frames recorded from the owner's gateway carry private messages; R1.8 and R1.9 then have no live check in stage 1 — define where fixtures come from and whether send is checked live (Q12).
13. NEW `docs/brd/stage-1.md:11,136-145` (Scope, Decisions) — two differences from `docs/plan.md` are not recorded: the config file moves from stage 2 to stage 1, and the plan's "backend mode with the shared token on loopback" fallback is neither kept nor dropped — record both (Q13).
14. NEW `docs/brd/stage-1.md:48,64-68,89` (R1.2, R1.3, R1.5) — listed edge cases have no acceptance criterion — add them (Q14).
15. NEW `docs/brd/stage-1.md:52,126` (R1.3, R1.10) — two processes on one state directory (two CLI runs now, the bridge and the CLI from stage 2) have no stated behaviour — state it (Q15).
Dismissed: none (no reviewers in this mode).
Manual checks for the user: none this round; the BRD's own `manual:` criteria are the subject of findings 3, 4 and 12.
Questions for the user:
- Q1 What is a session's `kind`, and how is the filter written? — recommendation: the bridge derives `kind` from the session key and row fields by a rule the BRD states, with a closed list of values and `other` for the rest; the filter is a list of glob patterns over that `kind`, exclude-only. Give two or three real keys of `recovered` and `heartbeat` sessions from your gateway so the rule is grounded.
- Q2 How is the minimum gateway version set? — recommendation: the highest method-level `since` of the methods used, raised by hand for any field the adapter cannot work without, with the source of each raise in the README; it must not exceed 2026.11.11. At connect, a method missing from `hello-ok.features.methods` gives `incompatible`; an `unknown method` at call time fails that call with a typed error and leaves the status alone.
- Q3 How is pairing checked by hand? — recommendation: two manual checks. Default gateway config: the first connect reaches `ready` with no approval and the device token is stored. With `gateway.nodes.pairing.autoApproveLocal: false`: the bridge prints the request id and command, and reaches `ready` after `openclaw devices approve`.
- Q4 How does the CLI show status over time and handle failure? — recommendation: `inkgate backend status --watch` prints every status change until interrupted, and it is the process that waits through pairing. One-shot commands wait for the first settled status up to a stated timeout, exit non-zero when the backend is not `ready`, require `--backend` when the config has more than one, and print a typed error for an unknown backend or session.
- Q5 Which backends may use the shared-token sources and plain `ws://`? — recommendation: `OPENCLAW_GATEWAY_TOKEN` and the local `openclaw.json` apply only to backends whose URL host is loopback; any other backend needs its own env name. `ws://` is accepted only for loopback hosts; other hosts need `wss://`, checked at config load.
- Q6 What happens on another auth mode, a rejected or expired pairing request, and a revoked token? — recommendation: stage 1 supports `token` mode only; any other mode, a missing local config or a non-literal token gives `unauthorized` with a message naming the cause. A rejected or expired request gives `unauthorized` with the reason. On a rejected device token the bridge deletes it and connects once with the shared token when one is available. `unauthorized` ends reconnecting until the process restarts, and the message says so.
- Q7 Paging or a limit for the sessions list, and is `lastPreview` in stage 1? — recommendation: one bounded page, default 200 newest, with `hasMore` in the result and no cursor. Add `lastPreview` to the session item now, since the plan's `/v1/sessions` returns it.
- Q8 Do `history`, `message` and `send` work on a filtered-out session? — recommendation: no; the filter applies to all four operations, and an excluded session gives the same typed not-found error as an unknown key.
- Q9 How does `send` behave in the four cases? — recommendation: no `queueMode` override, so the session's stored mode applies and a run is never interrupted; a reused key with different text gives a typed conflict error; text passes through unchanged, and the restriction on `/` commands is recorded as a stage 2 decision; `deliver` is left unset. Reword the guarantee to "within the same session, while the gateway retains the submission".
- Q10 What are the history defaults and signals? — recommendation: default `limit` 50, maximum 200; the result carries `cursorReset: true` on a fallback; the adapter follows older cursors past empty pages, so an empty result always means the start of history; messages with no text left and roles outside the three are dropped.
- Q11 Which transitions and which reconnect bound? — recommendation: the BRD lists the transitions as a table and the acceptance refers to it; at most one connect attempt per backend at a time, with the SDK's backoff of 1 s growing to 30 s; `AUTH_SCOPE_MISMATCH` and `OPERATOR_ACCESS_DENIED` give `unauthorized` with their own messages.
- Q12 Where do fixtures come from, and is send checked live in stage 1? — recommendation: fixtures are written by hand and validated in tests against the validators of `@openclaw/gateway-protocol`; nothing is recorded from the live gateway. Add `inkgate message <sessionKey> <messageId>` and `inkgate send <sessionKey> <text>` with a `manual:` criterion each.
- Q13 Are the two differences from the plan intended? — recommendation: yes for the config file (R1.2 needs it; templates stay in stage 2); drop the device-less backend-mode fallback, because it yields no device token. Record both under Decisions.
- Q14 Which acceptance criteria are missing? — recommendation: add "tests cover each edge case listed" to R1.2, R1.3 and R1.5, and name both READMEs in R1.5.
- Q15 What happens when two processes share the state directory? — recommendation: identity creation is create-exclusive, so both end with the same identity; token writes replace the file atomically and honour the SDK's `expectedToken` condition.

---

# Evidence

Sources I read myself:
- `docs/brd/stage-1.md`, `docs/plan.md`, `docs/progress.md`, `sdlc/protocol.md`, `sdlc/orchestrator.md`, `AGENTS.md`. There is no `user.md` in this round.
- The local OpenClaw 2026.11.11 docs under `$(npm root -g)/openclaw/docs/gateway/`: `protocol/auth.md`, `protocol/handshake.md`, `protocol/versioning.md`, `protocol/rpc-session-control.md`, `pairing.md`.
- The published packages `@openclaw/gateway-protocol@2026.12.7` and `@openclaw/gateway-client@2026.12.7` (the npm `latest` tag), unpacked and read, not executed: `protocol.schema.json`, `README.md`, `package.json`.

I did not connect to the live gateway. Claims about what the user's gateway returns (for example how its `recovered` sessions look) are therefore unverified, and Q1 asks for them.

## What holds

These BRD claims check out, so later rounds need not revisit them:
- Both SDK packages exist on npm under the MIT license and declare Node `>=22.19.0`, which matches R1.1.
- `hello-ok` carries `server.version` and `features.methods`, so the version and method checks in R1.5 have their inputs (`handshake.md`, "Hello response").
- `chat.history` returns opaque `olderCursor` and `newerCursor` values, `windowReset: true` when the source is gone, and references with `truncated: true` for oversized rows; `chat.message.get` reads one in full (`rpc-session-control.md`). R1.7 and R1.8 are implementable.
- `chat.send` requires `idempotencyKey`, and a same-key retry does not dispatch another turn (`rpc-session-control.md`, top section).
- The reference client closes with code 4000 on tick timeout, rejects every pending request and does not replay them (`versioning.md`, "Client constants"), as R1.4 expects.
- `PAIRING_REQUIRED` details carry `recommendedNextStep`, and `openclaw devices approve <requestId>` is the owner command (`auth.md`, `pairing.md:168-169`).

## Findings in detail

### 1. Session `kind` is undefined

R1.2 filters "kinds `recovered` and `heartbeat*`". R1.6 returns a `kind` per item and its acceptance fixture has "recovered, heartbeat, cron, telegram, main, subagent and dashboard sessions".

In `protocol.schema.json`, `SessionRow.kind` is `direct | group | global | unknown`. The string `recovered` occurs zero times in the schema and zero times in the local docs tree. `heartbeat` occurs in the schema only inside agent-config and wake definitions, never as a session kind. The gateway's own filters on `sessions.list` are `excludeCron`, `excludeSubagents`, `excludeSystem` and `excludeDock`.

The BRD's `kind` is therefore a bridge notion with no definition. The title examples in R1.6 ("derived from the key") suggest it comes from the session key, but no rule says so, and the tester cannot build the fixture or the architect the filter without one. Other row fields that could feed the rule: `createdVia` (`operator | spawn | channel | cron | talk | run | plugin | internal`), `channel`, `chatType`, `isMain`, `isBackground`, `spawnedBy`.

### 2. Minimum version derivation

R1.5 derives the minimum gateway version "from the `since` metadata in `protocol.schema.json` of every method and field it uses".

In the 2026.12.7 schema, `since` appears on all 583 entries under `methods` and nowhere under `definitions`: fields carry no `since`. The entries for `connect`, `sessions.list`, `chat.history`, `chat.message.get` and `chat.send` all read `<=2026.7`, which is an upper bound on an unknown introduction date, at month granularity.

A field the BRD requires is outside the schema altogether: `hasActiveRun` (R1.6) occurs zero times in `protocol.schema.json`; `SessionRow` allows additional properties, and only the local docs describe the field. The same question applies to `olderCursor`, `windowReset` and `lastMessagePreview`.

So the prescribed derivation yields "2026.7 or earlier" for methods and nothing for fields. The README would then state a minimum the bridge has not established.

Two further gaps in R1.5:
- The unknown-method rule maps one failing call to the backend status `incompatible`. With R1.4's fail-fast, that takes down every other method of the backend. The BRD does not say whether that is intended, and `hello-ok.features.methods` allows the check at connect time instead.
- The npm `latest` SDK (2026.12.7) is newer than the user's gateway (2026.11.11). If the derived minimum exceeds 2026.11.11, every manual criterion of the stage fails on the user's machine. The BRD sets no such ceiling. It also does not say what happens when `server.version` does not parse (a beta build such as `2026.12.9-beta.2`).

### 3. Silent local pairing

R1.3's manual criterion: "against the live gateway, pairing is approved with `openclaw devices approve` and the bridge reaches `ready`".

`pairing.md:291-314`: "By default, trusted local connections silently approve first-time device pairing plus role and scope upgrades." The user's gateway listens on loopback (`docs/plan.md:43`). The first connect with the shared token will most likely return `hello-ok` with a device token and never show `PAIRING_REQUIRED`, so the criterion as written cannot pass. `gateway.nodes.pairing.autoApproveLocal: false` restores the approval flow.

For the architect: the reference client's default `gateway-client` / `backend` identity "does not create a pairing record, so an unpaired identity receives no device token" (`handshake.md`, "Connection lifecycle and credentials"). The bridge has to declare another client id and mode to satisfy R1.3 at all.

### 4. Status over time and the CLI

R1.4's manual criterion needs a process that stays connected while the gateway stops and starts. Stage 1 delivers no daemon: the HTTP API is stage 2, and R1.10 describes three commands that "print" and, read plainly, exit. Running `inkgate backend status` three times shows three fresh connects and proves nothing about reconnect.

R1.4 also says "the bridge always starts". In stage 1 nothing but the CLI starts, so the sentence has no observable subject outside tests.

R1.10 has no "Edge cases" line. Unstated: what the command prints and returns while the status is `connecting` or `pairing_required`; whether any command waits for approval (R1.3 says the bridge "retries per `recommendedNextStep`", which needs a live process); `--backend` omitted with two backends; an unknown backend id; an unknown session key; exit codes.

### 5. Token sources and plaintext transport

R1.2 allows several backends, each with any `url`. R1.3 gives every OpenClaw backend the same two fallbacks: the global `OPENCLAW_GATEWAY_TOKEN` and the local `~/.openclaw/openclaw.json`. A config with the local gateway and a remote one sends the local gateway's shared secret to the remote host on its first connect. That breaks the Secrets rule in `AGENTS.md` in spirit: the secret leaves the machine it belongs to.

The client README: "The Node client also accepts plaintext `ws://` by default for loopback, private/link-local/CGNAT IP addresses, and `.local` or `.ts.net` hostnames. This allowlist does not provide encryption". The BRD puts "Docker and TLS" out of scope and says nothing on `ws://` to a non-loopback gateway, where the shared token and the device token would cross the network in clear. This is the stage 1 form of the "plain HTTP outside the home network" case.

### 6. Auth cases without an outcome

- "the local OpenClaw config is missing or has another auth mode" (line 60) lists a case and no behaviour. `auth.md` names the modes `token`, `password`, `trusted-proxy`, `none` and Tailscale identity; `authentication.md:16,91` adds SecretRef-backed credentials, so `gateway.auth.token` may not be a literal string in the file.
- A pending request can be rejected or expire. `auth.md`: "Rejection and expiry stop automatic reconnect until explicit user action." R1.4's status list has no state for it, and a headless bridge has no "explicit user action" defined.
- "status `unauthorized`, then a fresh pairing on the next bootstrap" (line 61): it is unclear whether the bridge falls back to the shared token on its own, when, and what happens when no shared token is available.
- No requirement says how a backend leaves `unauthorized`: by restart, or by re-reading the token sources on a timer.
- Terminology: the BRD calls the gateway's shared secret the "bootstrap token". The protocol has a different credential under that name, `connect.params.auth.bootstrapToken` (the setup-code flow, `auth.md`). The BRD should say "shared token" throughout.

### 7. Sessions list size and `lastPreview`

"hundreds of sessions (paging or a bounded limit)" leaves the choice open, `listSessions(backendId)` has no parameter for either, the caller cannot tell a cut list from a complete one, and the acceptance does not cover it. `sessions.list` supports `limit`, `offset` and `sortBy: "activity"`.

`docs/plan.md:85` gives `/v1/sessions` a `lastPreview` field. R1.6's item has none, while the gateway offers `includeLastMessage` and `lastMessagePreview`. Either stage 2 reopens the adapter or the plan's field is dropped; the BRD says neither.

### 8. Reach of the session filter

R1.6 applies the filter to the list. R1.7, R1.8 and R1.9 take any `sessionKey`. From stage 2 the key arrives from a reader in the URL (`/v1/sessions/:key/...`), so a reader could read or write a session the owner excluded. R1.9 says "sending is allowed to any listed session", which implies membership is checked, but no behaviour, edge case or test states it.

### 9. Send

From `rpc-session-control.md` and `ChatSendParams`:
- `queueMode` (`steer | followup | collect | interrupt`) decides what a send does to a session with an active run; `interrupt` aborts the current turn. R1.6 exposes `hasActiveRun`, so the case is expected, and R1.9 is silent on it.
- "Reusing a recorded key with different content returns `INVALID_REQUEST` with `details.reason: \"chat-request-conflict\"`." Not in R1.9's edge cases.
- The gateway interprets commands sent through `chat.send` (`handshake.md`: "`/config set` ... even when reached through lower-scoped `chat.send`"; the schema has `suppressCommandInterpretation`). The BRD puts "creating new sessions" out of scope, yet says nothing on text that begins with `/`.
- The schema has `deliver`. The BRD does not say whether an answer to a send into a channel session (the fixture has a Telegram one) also goes out to that channel.
- The guarantee "retries of the same submission never run the agent twice" exceeds the gateway's: it "does not cross a deleted or replaced session" and "idempotency retention is bounded".

### 10. History

- `limit` has no default and no maximum.
- "falls back to the newest page and says so": the signal is not named, so the acceptance cannot check it.
- "Continue through empty pages while the directional cursor is present; hidden rows still advance the cursor." With tool calls removed, a page can come back empty while older messages exist. The BRD's only empty case is "an empty session"; a caller that treats an empty page as the start of history loses the rest.
- Not stated: an assistant message whose content is only tool calls; a message with only non-text content (attachments are out of scope, images are a non-goal); rows with a role outside `user`, `assistant`, `system`.

### 11. Status transitions

R1.4 lists six statuses and asks that "tests cover each status transition". Without a list of allowed transitions the criterion cannot be checked as met or unmet, and the line between `connecting` and `unavailable` is not drawn.

"reconnect storms" is an edge case with no behaviour. The SDK backs off from 1 s to 30 s with jitter; the BRD names no bound.

`auth.md` gives two connect failures the status list does not place: `AUTH_SCOPE_MISMATCH` ("do not present this as a bad token") and `OPERATOR_ACCESS_DENIED` ("this is not a credential problem; keep reconnecting with backoff").

### 12. Fixtures and live coverage

The Constraints say "a fake gateway replays recorded frames" and R1.7 tests run "on recorded fixtures". Nobody is named as the recorder. Roles run unattended and `AGENTS.md` forbids tests from touching the live gateway; frames recorded from the owner's gateway would hold real messages and tokens, against "fixtures use fake values".

If fixtures are written by hand, they prove the adapter against the tester's reading of the protocol only. The manual criteria then cover status, the list and history, and leave R1.8 (`chat.message.get`) and R1.9 (`chat.send`) with no contact with a real gateway before stage 2. `chat.send` is the one operation with a side effect.

### 13. Differences from the plan

- `docs/plan.md:105` places "config file and templates" in stage 2. The BRD brings the config file into stage 1 (Scope, R1.2) without a line under Decisions. The move is reasonable; it is unrecorded.
- `docs/plan.md:71`: "Backend mode with the shared token on loopback is a fallback for the Mac only." The BRD neither requires nor excludes it.
- The developer CLI, the compatibility check and multi-backend support are also beyond the plan's stage 1 line, and each is recorded under Decisions, so they are not findings.

### 14. Acceptance gaps

- R1.3 lists eight behaviours and edge cases; its acceptance checks three. Unchecked: token-source precedence (env before file); "no token → `unauthorized` with the lookup message"; the missing-config and other-mode cases; that only `operator.read` and `operator.write` are requested; `0600` on the identity file; too-open state files; the scope upgrade.
- R1.2's acceptance omits a configured session filter and the bootstrap source settings.
- R1.5's acceptance has no test for "older than the minimum" or "v5 only", and says "the README" where the behaviour says "both READMEs".

### 15. Two processes, one state directory

R1.10 says the CLI uses "the same config and state as the bridge". Two CLI runs at once in stage 1, or the bridge and the CLI from stage 2, share one identity file and one token file. On first use both may create an identity, and the gateway then holds a pairing for a key one of them has overwritten. The SDK expects hosts to honour an `expectedToken` condition on token writes for this reason (client README, "Hosts should honour the optional `expectedToken` storage condition").

## Edge cases from the judge checklist

| Case | In this BRD |
|---|---|
| Gateway down | Covered: R1.4 `unavailable`, fail-fast, reconnect |
| Pairing pending | Partly: `pairing_required` exists; rejection, expiry and the manual check are open (findings 3, 6) |
| Token revoked | Ambiguous (finding 6) |
| Reader offline or Wi-Fi dropping | No reader in stage 1; the adapter's share is the idempotent send (finding 9) |
| Empty sessions | Covered: R1.6 zero sessions, R1.7 empty session |
| Huge sessions | Open: list size (finding 7), page defaults and empty pages (finding 10) |
| Message larger than a page | Covered: R1.7 `truncated`, R1.8 full read and its typed error |
| Plain HTTP outside the home network | Reader link is stage 2 and 6; the gateway link has the same gap (finding 5) |
| Two readers at once | Stage 2; the stage 1 form is two processes on one state directory (finding 15) |
