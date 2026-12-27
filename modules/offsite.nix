{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

# the array onto external disks that leave the flat (settings.offsite), from
# borg ui (https://github.com/karanhudia/borg-ui): a web ui over borg, one
# encrypted repo per disk, a backup started by its button. a disk is mounted
# when borg ui first opens it and unmounted again a minute after the last
# access, so it can be pulled. the disks are wiped and set up by
# `just offsite-init`, which borg ui cannot do. the reminder and the "done"
# are uptime kuma push monitors, one per disk (modules/uptime-kuma.nix), fed
# by a post-backup hook in borg ui (docs/backup.md)

let
  cfg = settings.offsite;
  inherit (settings.storage) root;
  port = settings.ports.borgUi;
  stateDir = "/var/lib/borg-ui";
  cacheDir = "/var/cache/borg-ui";
  # INITIAL_ADMIN_PASSWORD, from gen-secrets (modules/secrets.nix)
  secretsEnv = "/var/lib/offsite/borg-ui.env";
  # the oci-containers module's RuntimeDirectory is the container name
  envFile = "/run/borg-ui/env";
  uid = toString config.users.users.${settings.user}.uid;

  mountPoint = d: "/mnt/offsite/${d}";

  # lab's gid is allocated by nixos (as in modules/metube.nix)
  prepare = pkgs.writeShellScript "borg-ui-prepare" ''
    set -euo pipefail
    printf 'PGID=%s\n' "$(${lib.getExe pkgs.getent} group ${settings.group} | cut -d: -f3)" \
      > ${envFile}
  '';
in
{
  options.lab.offsite.pushToken = lib.mkOption {
    type = lib.types.functionTo lib.types.str;
    readOnly = true;
    internal = true;
    description = "The uptime kuma push token of an offsite disk's monitor.";
  };

  config = {
    lab.offsite.pushToken = d: "lab-${d}";

    assertions = [
      {
        # a label is also a mount point's name
        assertion = lib.all (d: builtins.match "[a-z0-9-]+" d != null) cfg.disks;
        message = "settings.offsite.disks: lower-case letters, digits and dashes only";
      }
    ];

    # an automount: mounted on the first access, from borg ui or the shell,
    # and unmounted a minute after the last. not waited for at boot, and an
    # access with the disk not there fails after the device timeout
    fileSystems = lib.listToAttrs (
      map (
        d:
        lib.nameValuePair (mountPoint d) {
          device = "/dev/disk/by-label/${d}";
          fsType = "ext4";
          options = [
            "noauto"
            "nofail"
            "noatime"
            "x-systemd.automount"
            "x-systemd.idle-timeout=1min"
            "x-systemd.device-timeout=10s"
          ];
        }
      ) cfg.disks
    );

    # the container runs as ak, its /data and borg's cache are his
    systemd.tmpfiles.rules = [
      "d /mnt/offsite 0755 root root -"
      "d ${stateDir} 0750 ${uid} ${uid} -"
      "d ${cacheDir} 0750 ${uid} ${uid} -"
    ];

    virtualisation.oci-containers.containers.borg-ui = {
      inherit (cfg) image;

      environment = {
        TZ = config.time.timeZone;
        # the app and borg run as this; the group comes from the env file.
        # the repos on the disks are ak's (`just offsite-init`)
        PUID = uid;
        # upstream asks a licence server at every start and every hour for a
        # trial of its paid features; the free ones need no key
        ENABLE_STARTUP_LICENSE_SYNC = "false";
        # upstream sends the backend's error reports to its own service from
        # the first start; the web ui's stop at "No thanks" on the first login
        ERROR_REPORTING_ENABLED = "false";
        # an in-memory archive cache in place of a redis of its own
        REDIS_HOST = "disabled";
        # its file browser's roots
        LOCAL_MOUNT_POINTS = "/local/storage,/offsite";
        # the first `borg info` of a repo of the whole array builds borg's
        # cache, longer than upstream's ten minutes
        BORG_INFO_TIMEOUT = "7200";
      };
      environmentFiles = [
        envFile
        secretsEnv
      ];

      volumes = [
        "${stateDir}:/data"
        "${cacheDir}:/home/borg/.cache/borg"
        # what is backed up; read-only, so a restore goes to a disk or /data
        "${root}:/local/storage:ro"
        # the disks' automounts, rslave: a mount made on the host after the
        # container started shows inside it, and so does the unmount
        "/mnt/offsite:/offsite:rslave"
      ];

      # borg reads every file on the array, not only what ak may read
      capabilities.DAC_READ_SEARCH = true;

      # 8081 inside; on the host that is otbr-agent's rest api (modules/thread.nix)
      ports = [ "${toString port}:8081/tcp" ];
    };

    systemd.services.podman-borg-ui = {
      # a bind of an unmounted array would show borg an empty mount point
      unitConfig.RequiresMountsFor = [ root ];
      path = [ pkgs.coreutils ];
      serviceConfig.ExecStartPre = lib.mkBefore [ "${prepare}" ];
    };
  };
}
