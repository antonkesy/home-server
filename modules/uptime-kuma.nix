{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

let
  inherit (settings) domain subdomains ports;

  # DynamicUser: the state is under private/, /var/lib/uptime-kuma only a
  # link to it once the service has run. the password goes there directly
  # (modules/secrets.nix), so it can be made before the first start
  adminPass = "/var/lib/private/uptime-kuma/admin-pass";

  # one monitor per start page card, asking what the card's dot asks
  # (modules/overview.nix): /up/<key> already knows how each service is
  # checked, the ones with no http of their own included. a status below
  # 500 is up, as the start page counts it, and no redirect is followed:
  # one would lead back to the start page itself. not itself
  cards = map (c: {
    inherit (c) name;
    type = "http";
    method = "GET";
    url = "https://${subdomains.overview}.${domain}/up/${c.key}";
    accepted_statuscodes = [ "200-499" ];
    maxredirects = 0;
    timeout = 48;
  }) (lib.filter (c: c.key != "uptimeKuma") config.lab.overview.cards);

  # three pings each, as the ui's form does; the response time is their mean
  ping = name: hostname: {
    inherit name hostname;
    type = "ping";
    ping_count = 3;
    ping_numeric = true;
    packetSize = 56;
    ping_per_request_timeout = 2;
    timeout = 10;
  };

  # the line, from the router out: the router answering is the LAN, the two
  # public resolvers are the line (two, so one provider's outage is not
  # mistaken for the line's), a public name through pi-hole is DNS, and a
  # page over https is all of it together. the resolvers by their names, as
  # the start page shows them, which the host resolves through upstreamDns
  # (modules/pihole.nix), not pi-hole. the speed is speedtest tracker's
  # (modules/speedtest-tracker.nix), whose card is above
  internet = [
    (ping "Router" settings.lan.router)
    (ping "Internet: Cloudflare (one.one.one.one)" "one.one.one.one")
    (ping "Internet: Quad9 (dns.quad9.net)" "dns.quad9.net")
    {
      name = "Internet: DNS through Pi-hole";
      type = "dns";
      hostname = "example.com";
      dns_resolve_server = settings.lan.address;
      dns_resolve_type = "A";
      port = ports.dns;
    }
    {
      name = "Internet: HTTPS";
      type = "http";
      method = "GET";
      url = "https://cloudflare.com/cdn-cgi/trace";
      accepted_statuscodes = [ "200-299" ];
      maxredirects = 10;
      timeout = 48;
    }
  ];

  # the offsite disks (modules/offsite.nix): each job pushes when it is done,
  # so a disk not backed up for its turn of the rotation turns red. that is
  # the reminder; the one red is the one to plug in
  offsite = map (d: {
    name = "Offsite: ${d}";
    type = "push";
    pushToken = config.lab.offsite.pushToken d;
    interval = settings.offsite.everyDays * lib.length settings.offsite.disks * 86400;
    retryInterval = 3600;
    maxretries = 0;
  }) settings.offsite.disks;

  monitors = cards ++ internet ++ offsite;

  # the status page the start page shows on its right (modules/overview.nix),
  # also at https://<subdomain>/status/<slug>
  statusPage = {
    slug = "lab";
    title = settings.hostName;
    groups = [
      {
        name = "Services";
        monitors = map (m: m.name) cards;
      }
      {
        name = "Internet";
        monitors = map (m: m.name) internet;
      }
      {
        name = "Offsite";
        monitors = map (m: m.name) offsite;
      }
    ];
  };

  setup = pkgs.writers.writePython3Bin "uptime-kuma-setup" {
    libraries = ps: [
      ps.python-socketio
      ps.websocket-client
    ];
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ../scripts/uptime-kuma-setup.py);
in
{
  options.lab.uptimeKuma.statusPage = lib.mkOption {
    type = lib.types.str;
    readOnly = true;
    internal = true;
    description = "The slug of the status page uptime-kuma-setup keeps.";
  };

  config.lab.uptimeKuma.statusPage = statusPage.slug;

  config.services.uptime-kuma = {
    enable = true;
    settings = {
      # on every interface, like the rest (modules/tailscale.nix); nginx
      # serves it at the subdomain (modules/proxy.nix)
      HOST = "0.0.0.0";
      PORT = toString ports.uptimeKuma;
    };
  };

  # reconciled on every start, like immich-setup and forgejo-setup; a
  # notification is the one thing set up by hand, in the ui
  config.systemd.services.uptime-kuma-setup = {
    description = "create the uptime kuma admin, a monitor per service and the status page";
    wantedBy = [ "multi-user.target" ];
    after = [ "uptime-kuma.service" ];
    requires = [ "uptime-kuma.service" ];
    # the list is a store path in here, so a new or dropped service changes
    # the unit and a switch reruns it
    environment = {
      KUMA_URL = "http://127.0.0.1:${toString ports.uptimeKuma}";
      KUMA_USER = settings.user;
      KUMA_PASS_FILE = adminPass;
      KUMA_MONITORS = pkgs.writeText "uptime-kuma-monitors.json" (builtins.toJSON monitors);
      KUMA_STATUS_PAGE = pkgs.writeText "uptime-kuma-status-page.json" (builtins.toJSON statusPage);
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "5min";
      ExecStart = lib.getExe setup;
    };
  };
}
