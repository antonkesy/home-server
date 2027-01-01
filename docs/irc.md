# IRC

## The bouncer

`modules/soju.nix`: soju keeps `mynick` on Libera.Chat
connected and holds the history while no client is attached. A client
connects to `irc.home.example:6697` over TLS as `ak` with the password from
`just passwords`, and sees one server per network. To log in to NickServ,
register the nick once through the bouncer (`/msg NickServ REGISTER ...`),
then `just libera-pw` (also asked by `just install` until one is stored;
empty skips). More
networks: `/msg BouncerServ network create -addr <host>`, or
`soju.networks` in `settings.nix` before the first start.

## Connecting a client

soju is the bouncer: it stays on Libera.Chat as `mynick` around the clock
and keeps the history, and a client connects to soju, not to Libera. The
name `irc.home.example` resolves through Pi-hole only, so the phone or laptop
has to be on the LAN, or on the tailnet with lab as its DNS ([network](network.md#tailscale)). The certificate is the `*.home.example` wildcard, so a client
rejects it until `just acme-token` has run.

| Setting  | Value                                     |
| -------- | ----------------------------------------- |
| Server   | `irc.home.example`                        |
| Port     | `6697`, TLS on                            |
| Username | `ak`                                      |
| Password | the soju line of `just passwords` on lab  |
| Nickname | anything; soju shows Libera's `mynick`    |

- **gamja** (any browser): [https://chat.home.example](https://chat.home.example),
  served by lab itself; log in as `ak` with the password. Nothing to
  install, and it is the same session as every other client.
- **Goguma** (Android): server `irc.home.example`, nickname `ak`, the
  password. It lists Libera as its own network.
- **Halloy** (desktop), in its `config.toml`:

  ```toml
  [servers.lab]
  server = "irc.home.example"
  port = 6697
  use_tls = true
  nickname = "mynick"

  [servers.lab.sasl.plain]
  username = "ak"
  password = "<the soju password>"
  ```

  Libera then shows up as a server of its own under `lab`.

- **Any other client**: the table above, with SASL PLAIN or a server
  password. One that does not know soju's networks logs in as `ak/libera`
  instead, one connection per network, and as `ak/libera@<device>` gets
  its own backlog per device.

soju joins the channels listed under `soju.networks` in `settings.nix`
(`#handbrake`, `#handbrake-dev`) itself, so every client finds them there.
`/join #channel` from any client and soju stays in it, also while every
client is closed; the next connect replays what was said. `/part` leaves for
good, `/part #channel detach` keeps it joined but out of the client's list.
The NickServ login is `just libera-pw` ([above](#the-bouncer)), and
`/msg BouncerServ help` lists what else soju does, e.g. more networks.
