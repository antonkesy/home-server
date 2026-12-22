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
  # checked, the ones with no http of their own included. not itself
  monitors = map (c: {
    inherit (c) name;
    url = "https://${subdomains.overview}.${domain}/up/${c.key}";
  }) (lib.filter (c: c.key != "uptimeKuma") config.lab.overview.cards);

  setup = pkgs.writers.writePython3Bin "uptime-kuma-setup" {
    libraries = ps: [
      ps.python-socketio
      ps.websocket-client
    ];
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ../scripts/uptime-kuma-setup.py);
in
{
  services.uptime-kuma = {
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
  systemd.services.uptime-kuma-setup = {
    description = "create the uptime kuma admin and a monitor per service";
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
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "5min";
      ExecStart = lib.getExe setup;
    };
  };
}
