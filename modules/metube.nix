{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

let
  mcfg = settings.metube;
  port = settings.ports.metube;
  stateDir = "/var/lib/metube";
  uid = toString config.users.users.${settings.user}.uid;
  # the oci-containers module's RuntimeDirectory is the container name
  envFile = "/run/metube/env";

  # the share the download dir sits in, e.g. YouTube
  share = lib.head (lib.splitString "/" (lib.removePrefix "${settings.storage.root}/" mcfg.dir));

  # ak's uid is fixed (modules/users.nix), lab's gid is allocated by nixos.
  # the download dir is not one of storage.dirs, so it is made here, inside
  # its share's setgid tree with the default acl (modules/storage.nix)
  prepare = pkgs.writeShellScript "metube-prepare" ''
    set -euo pipefail
    printf 'PGID=%s\n' "$(${lib.getExe pkgs.getent} group ${settings.group} | cut -d: -f3)" \
      > ${envFile}
    install -d -o ${settings.user} -g ${settings.group} -m 2775 ${lib.escapeShellArg mcfg.dir}
  '';
in
{
  assertions = [
    {
      assertion =
        lib.hasPrefix "${settings.storage.root}/" mcfg.dir && lib.elem share settings.storage.dirs;
      message = "settings.metube.dir must be inside one of storage.dirs";
    }
  ];

  # the container runs as ak; with CHOWN_DIRS off nothing is chowned at start,
  # so these are his from the beginning
  systemd.tmpfiles.rules = [
    "d ${stateDir} 0750 ${uid} ${uid} -"
    "d ${stateDir}/state 0750 ${uid} ${uid} -"
    "d ${stateDir}/temp 0750 ${uid} ${uid} -"
  ];

  virtualisation.oci-containers.containers.metube = {
    inherit (mcfg) image;

    environment = {
      TZ = config.time.timeZone;
      # downloads are written as this; the group comes from the env file
      PUID = uid;
      # group-writable is the rule on the array (modules/storage.nix)
      UMASK = "002";
      # upstream chowns the download dir at every start, which on the array
      # is a walk of the share; the dirs are already ak's
      CHOWN_DIRS = "false";
      DOWNLOAD_DIR = "/downloads";
      # upstream: both under /downloads, i.e. the array. queue, history,
      # subscriptions and an uploaded cookies file stay on the SSD, and a
      # video is staged there before it is moved onto the array
      STATE_DIR = "/state";
      TEMP_DIR = "/temp";
      # the advanced options' folder field stays inside the download dir
      CUSTOM_DIRS = "true";
      CREATE_CUSTOM_DIRS = "true";
    };
    environmentFiles = [ envFile ];

    volumes = [
      "${mcfg.dir}:/downloads"
      "${stateDir}/state:/state"
      "${stateDir}/temp:/temp"
    ];

    # 8081 inside; on the host that is otbr-agent's rest api (modules/thread.nix)
    ports = [ "${toString port}:8081/tcp" ];
  };

  systemd.services.podman-metube = {
    # a bind of an unmounted array would build the download dir on the SSD
    unitConfig.RequiresMountsFor = [ mcfg.dir ];
    path = [ pkgs.coreutils ];
    serviceConfig.ExecStartPre = lib.mkBefore [ "${prepare}" ];
    # the app exits on SIGTERM with 128 + 15 rather than 0, so every stop
    # (the weekly backup's, a switch's) was logged as a failure
    serviceConfig.SuccessExitStatus = [ 143 ];
  };
}
