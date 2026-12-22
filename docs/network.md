# Network

## Wi-Fi

Wi-Fi (`modules/wifi.nix`) is lab's link to the LAN. wpa_supplicant
joins `wifi.ssid` from `settings.nix` on whatever wireless card it finds,
and dhcpcd takes the lease as on a cable; a cable plugged in as well still
works and is preferred. The passphrase is not in the repo: `just wifi-psk`
writes it to `/var/lib/wifi/secrets`, readable only by root and the
`wpa_supplicant` group, and it is in the backup. Until then the file is
empty and the network is skipped. Once, in the TP-Link BE550's web UI
(`http://192.168.0.1`): Advanced > Network > DHCP Server > Address
Reservation, add lab's Wi-Fi MAC with `192.168.0.29` (`lan.address`) -
everything on the LAN, Pi-hole's DNS included, expects lab there. The card keeps its own MAC, so the lease
holds. `wifi.country` sets the regulatory domain, without which most of the
5 GHz channels stay off. wpa_supplicant rejoins a dropped network by
itself and is restarted when it dies; `wifi-watchdog` pings the router
every minute and restarts it after five minutes without a reply, for a
card that stays associated while nothing gets through.

## LAN names

Pi-hole serves `lab` and `lab.home.arpa` from the server's
`/etc/hosts`. Nothing is forwarded to the router: the TP-Link answers no
DNS, so a lookup sent there only times out.

## Pi-hole

Pi-hole is v6: settings use `FTLCONF_<section>_<key>` and are read-only
in the web UI. Allow/deny entries are listed in `settings.nix`
(`pihole.domains`) and added on every boot; deleting one there does not
remove it from Pi-hole. The host itself resolves through public DNS, so a broken
container cannot lock you out of `just rollback`.

## Reverse proxy

Reverse proxy (`modules/proxy.nix`). nginx serves every web UI at
`https://<name>.antonkesy.de`. The names are in `subdomains` in `settings.nix`
and go into `/etc/hosts`, which is how Pi-hole learns them. The public zone
at Hostinger does not name them, so they resolve only for clients that ask
Pi-hole: the LAN, and a tailnet peer whose DNS is lab. One Let's Encrypt
wildcard covers all of them, through a DNS-01 challenge at Hostinger, so
nothing is reachable from the internet and the names stay out of the
certificate logs. Once: in hPanel, Account > API, create a token, then
`just acme-token` on lab. Until then nginx serves a self-signed stand-in
and the order is skipped. `acme-renew-antonkesy.de.timer` renews it from
then on. Plain HTTP for any other name, `http://lab` included,
redirects to the start page; HTTPS for an unknown name is refused. Nextcloud is its own nginx vhost, plus a plain-HTTP copy of it on
:8080 with `fastcgi_param HTTPS off`; on one shared vhost Nextcloud would
mark its cookies Secure and the browser would drop them over HTTP.

## Tailscale

Tailscale (`modules/tailscale.nix`) makes lab reachable from outside.
`just tailscale-up` once prints the login URL; the node key then lives in
`/var/lib/tailscale` and is in the backup. `tailscale0` is a trusted
interface, so every service answers to a tailnet peer as it would on the
LAN. The node advertises `192.168.0.0/24` - approve the route in the
admin console to reach the rest of the LAN through it - and keeps its own
DNS (`--accept-dns=false`), because the Pi-hole on this host would
otherwise be replaced by the tailnet's MagicDNS. Flags are in
`extraSetFlags` and re-applied on every start.

For `https://<name>.antonkesy.de` from a tailnet peer, once in the admin
console: approve the route, and under DNS > Nameservers add lab's tailnet
address (`100.80.178.105`) as a custom nameserver restricted to
`antonkesy.de`. The peer then asks Pi-hole for those names only, gets the
LAN address and reaches it through the route. The Home Assistant app
blocks plain `http://` off the home Wi-Fi ("insecure connection
blocked"), so it needs the HTTPS name as its URL. An app excluded from
the VPN in the Tailscale app's split tunneling asks the carrier's DNS instead
and finds no such name.

## SSH

Password authentication stays on until a key is in
`modules/users.nix`; then set `PasswordAuthentication = false` in
`modules/ssh.nix`.
