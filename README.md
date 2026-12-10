# inkgate

*English · [Русский](README.ru.md)*

Read your AI agents' results on an E-Ink reader.

inkgate is a client for agent gateways ([OpenClaw](https://github.com/openclaw/openclaw) first,
Hermes next) on PocketBook e-readers, starting with the **InkPad 4**. It is built for reading:
long reports, research and answers, laid out as pages. Input stays minimal: templates and
short commands.

> **Status:** early development. Nothing to install yet.

## How it works

```
PocketBook InkPad 4  ──HTTP(S) + device token──▶  inkgate bridge  ──WebSocket──▶  OpenClaw gateway
   (Rust app)                                      (Node, next to                   (or Hermes, later)
                                                    the gateway)
```

- **bridge/** is a small Node/TypeScript service that runs next to the gateway. It speaks the
  gateway protocol through the official `@openclaw/gateway-client` (handshake, device identity,
  pairing). It turns agent output into page-friendly text blocks and serves a plain JSON API.
- **device/** is the e-reader app, written in Rust on
  [inkview-rs](https://github.com/simmsb/inkview-rs). It lists sessions, pages through answers
  and sends template commands.

Gateway credentials never leave the bridge. The reader only holds its own revocable token.

## Connection profiles

The reader keeps several profiles. Pick one at startup:

- **Home:** the bridge runs on your machine in the local network, e.g. `http://192.168.1.10:8787`.
- **Remote:** the bridge runs on a server behind HTTPS, e.g. `https://inkgate.example.com`.

## Pairing a reader

You never type a token on the reader. Pairing works like OpenClaw's Telegram pairing:

1. On the reader, add a profile, enter the bridge URL and tap **Connect**. A short code appears,
   e.g. `K7Q-42M`.
2. On the bridge host:
   ```sh
   inkgate devices list
   inkgate devices approve K7Q42M
   ```
3. The reader picks up its token and you're in. To revoke it, run `inkgate devices revoke <id>`.

The bridge itself is paired with the OpenClaw gateway once, with
`openclaw devices list` and `openclaw devices approve <requestId>`.

## Building

*Coming with the first working milestone.* The bridge needs Node 22. The reader app is
cross-compiled with `cargo zigbuild` for `armv7-unknown-linux-gnueabi.2.23`. You install it by
copying `inkgate.app` to `applications/` on the reader.

## Roadmap

- [ ] Bridge: OpenClaw adapter, render pipeline, HTTP API, reader pairing
- [ ] Reader app: profiles, sessions, paged reader, templates
- [ ] Remote deployment (Docker + TLS)
- [ ] Optional OPDS/EPUB feed
- [ ] Hermes adapter

## License

[MIT](LICENSE)
