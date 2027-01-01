{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

let
  ccfg = settings.convertx;
  # a DynamicUser: really /var/cache/private/convertx. a cache, as everything
  # in it is deleted after a while anyway; not in the archive
  stateDir = "/var/cache/convertx";
in
{
  # nixpkgs has the package, with every converter it calls, but no module
  systemd.services.convertx = {
    description = "convertx, a file converter in the browser";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    environment = {
      PORT = toString settings.ports.convertx;
      TZ = config.time.timeZone;
      # no login, like microbin; each browser sees its own files only
      ALLOW_UNAUTHENTICATED = "true";
      # the cookie also over http://lab:<port>, not just through nginx
      HTTP_ALLOWED = "true";
      AUTO_DELETE_EVERY_N_HOURS = toString ccfg.keepHours;
      # files of one upload at a time; upstream starts them all at once
      MAX_CONVERT_PROCESS = toString ccfg.parallel;
      # libreoffice, inkscape and calibre keep a profile there
      HOME = stateDir;
      # lab has no desktop, so no fonts for a document to be laid out in
      FONTCONFIG_FILE = pkgs.makeFontsConf {
        fontDirectories = [
          pkgs.dejavu_fonts
          pkgs.liberation_ttf
          pkgs.noto-fonts
          pkgs.noto-fonts-color-emoji
        ];
      };
    };

    serviceConfig = {
      ExecStart = lib.getExe pkgs.convertx;
      Restart = "on-failure";
      DynamicUser = true;
      CacheDirectory = "convertx";
      CacheDirectoryMode = "0700";
      # it keeps uploads, results and its database in ./data
      WorkingDirectory = stateDir;
      UMask = "0077";

      # a video conversion takes every core for as long as it runs: the rest
      # of lab goes first. an upload is held in memory until it is complete
      Nice = 10;
      CPUWeight = 20;
      IOWeight = 20;
      MemoryMax = ccfg.memoryMax;
      # a conversion that runs out of memory fails alone
      OOMPolicy = "continue";

      # two dozen parsers fed with any file, without a login: they reach
      # neither the array, nor the other services' state, nor the internet
      InaccessiblePaths = [
        "-${settings.storage.root}"
        "-/var/lib"
      ];
      IPAddressDeny = "any";
      IPAddressAllow = [
        "localhost"
        settings.lan.subnet
        # the tailnet
        "100.64.0.0/10"
      ];
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectProc = "invisible";
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      RestrictAddressFamilies = [
        "AF_UNIX"
        "AF_INET"
        "AF_INET6"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      LockPersonality = true;
      CapabilityBoundingSet = "";
      SystemCallArchitectures = "native";
    };
  };
}
