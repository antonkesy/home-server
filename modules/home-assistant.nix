{
  config,
  pkgs,
  settings,
  ...
}:

let
  cfg = config.services.home-assistant;

  # since 2026.9 home assistant imports `http:` from configuration.yaml once,
  # stages it as a trial that reverts unless confirmed in the ui within 5 min,
  # and ignores the yaml after. so the store itself is written on every start,
  # as the already confirmed config; a change made in the ui (settings >
  # system > network) lasts until the next restart
  httpStore = pkgs.writeText "hass-http.json" (
    builtins.toJSON {
      version = 2;
      minor_version = 2;
      key = "http";
      data = {
        stable = {
          server_host = [ "0.0.0.0" ];
          server_port = settings.ports.homeAssistant;
          # nginx (modules/proxy.nix); a forwarded request from anywhere else
          # is refused
          use_x_forwarded_for = true;
          trusted_proxies = [
            "127.0.0.1/32"
            "::1/128"
          ];
          # the rest are home assistant's defaults
          cors_allowed_origins = [ "https://cast.home-assistant.io" ];
          login_attempts_threshold = -1;
          ip_ban_enabled = true;
          ssl_profile = "modern";
          use_x_frame_options = true;
          created_at = "1970-01-01T00:00:00+00:00";
          error = null;
          error_message = null;
        };
        pending = null;
        yaml_migration_done = true;
      };
    }
  );
in
{
  services.home-assistant = {
    enable = true;
    # upstream's defaults, plus matter (modules/matter.nix), the thread border
    # router and thread's own panel (modules/thread.nix), upnp (the router, found by
    # ssdp; without it the discovery fails on a missing module), ibeacon
    # (bluetooth devices nearby, the same failure), pi_hole (its numbers and
    # its switch, modules/pihole.nix), zha, and in private.nix the ones for
    # single devices, such as the vacuum's cloud. an
    # integration added in the ui only loads when its component is built in;
    # without it the config flow fails with "invalid handler specified".
    # zha also gets the unit access to the serial ports (the dongle in
    # settings.usb); its network lives in zigbee.db, which lab-backup snapshots
    extraComponents = [
      "default_config"
      "met"
    ]
    ++ builtins.sort builtins.lessThan (
      [
        "esphome"
        "ibeacon"
        "matter"
        "otbr"
        "pi_hole"
        "thread"
        "upnp"
        "zha"
      ]
      ++ settings.homeAssistant.integrations
    );
    config = {
      default_config = { };
      # celsius, and km, kg, l with it; read on every start, over what the ui
      # set. a temperature_unit of its own is no longer read
      homeassistant.unit_system = "metric";
      # the ui editors save to these files and reload from them; without the
      # includes a new automation, script or scene never loads and the editor
      # times out waiting for it
      automation = "!include automations.yaml";
      script = "!include scripts.yaml";
      scene = "!include scenes.yaml";
    };
  };

  systemd.services.home-assistant = {
    preStart = ''
      install -D -m 600 ${httpStore} "${cfg.configDir}/.storage/http"
      # a missing include fails the whole config; created empty, as on onboarding
      cd "${cfg.configDir}"
      [ -e automations.yaml ] || echo '[]' > automations.yaml
      touch scripts.yaml scenes.yaml
    '';
    # the store is only read at start; a reload would keep the old one
    restartTriggers = [ httpStore ];
  };
}
