{ config, pkgs, ... }:

let
  # what matter-server runs for a device firmware update (the update entities in
  # home assistant): it serves the image to the device and is looked up on PATH
  # by name. nixpkgs has none, so this is the prebuilt binary upstream's docker
  # image downloads (same release as python-matter-server's Dockerfile)
  otaProvider = pkgs.stdenv.mkDerivation rec {
    pname = "chip-ota-provider-app";
    version = "2025.9.0";
    src = pkgs.fetchurl {
      url = "https://github.com/home-assistant-libs/matter-linux-ota-provider/releases/download/${version}/chip-ota-provider-app-x86-64";
      hash = "sha256-RVDfevZSnkYgRj0cASf4MOwkBMgXrUxjQ7KeMs7AFE4=";
    };
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [
      pkgs.libnl
      pkgs.stdenv.cc.cc.lib
    ];
    installPhase = ''
      install -Dm755 $src $out/bin/chip-ota-provider-app
    '';
    meta.mainProgram = "chip-ota-provider-app";
  };
in
{
  # the matter controller home assistant's matter integration talks to, at
  # ws://localhost:5580/ws (the url the integration suggests). the websocket
  # has no login, so it stays off the firewall and out of settings.ports.
  # its state under /var/lib/private/matter-server is the fabric itself: lose
  # it and every device has to be paired again (lab-backup keeps it)
  services.matter-server = {
    enable = true;
    # built against a newer cryptography than upstream pins, which rejects one
    # of the PAA root certificates fetched at start; the uncaught error stopped
    # the websocket from ever opening ("Failed to connect" in home assistant).
    # an unreadable certificate is skipped instead
    package = pkgs.python-matter-server.overridePythonAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./matter-skip-bad-paa-cert.patch ];
    });
  };

  # without it an update fails with "No such file or directory:
  # 'chip-ota-provider-app'"
  systemd.services.matter-server.path = [ otaProvider ];

  # discovery and the devices' own traffic, over ipv6 on the LAN. the NixOS
  # firewall drops inbound multicast, so mDNS answers need 5353 open; 5540 is
  # matter's operational port
  networking.firewall.allowedUDPPorts = [
    5353
    5540
  ];

  # the controller itself listens on random ephemeral ports, a new set on
  # every start. a thread device (modules/thread.nix) reports to it on its
  # own, at the latest every 15 minutes, long after udp's conntrack entry
  # (2 minutes at most) is gone, so the firewall dropped those reports: a
  # button press only arrived when the subscription timed out and was set up
  # again, up to 15 minutes later. the mesh only reaches lab through the
  # border router's interface, so the ephemeral range is open there alone
  networking.firewall.interfaces.${config.services.openthread-border-router.interfaceName}.allowedUDPPortRanges =
    [
      {
        from = 32768;
        to = 60999;
      }
    ];
}
