{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

# the array onto external disks that leave the flat (settings.offsite), with
# nixos's own borgbackup jobs: one per disk, encrypted, a repo on the disk.
# `just backup-offsite` (sets a new disk up first) or the start page's
# Offsite page starts its job in the background, which mounts the disk,
# backs up, prunes, and unmounts it again. `lab-offsite` says how it stands
# (scripts/lab-offsite.sh). the reminder and the "done" are also uptime kuma
# push monitors, one per disk (modules/uptime-kuma.nix)

let
  cfg = settings.offsite;
  inherit (settings.storage) root;

  mountPoint = d: "/mnt/offsite/${d}";
  passphrase = "/var/lib/offsite/passphrase";
  # a file per disk, touched by its last successful backup
  stamps = "/var/lib/offsite/last";

  tool = pkgs.writeShellApplication {
    name = "lab-offsite";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.util-linux
      pkgs.jq
      config.systemd.package
    ];
    runtimeEnv = {
      LAB_OFFSITE_DISKS = lib.concatStringsSep " " cfg.disks;
      LAB_OFFSITE_EVERY_DAYS = cfg.everyDays;
      LAB_OFFSITE_STAMPS = stamps;
      LAB_STORAGE = root;
    };
    text = builtins.readFile ../scripts/lab-offsite.sh;
  };
  push =
    d: query:
    "${lib.getExe pkgs.curl} -fsS -m 10 -o /dev/null 'http://127.0.0.1:${toString settings.ports.uptimeKuma}/api/push/${config.lab.offsite.pushToken d}?${query}' || true";
in
{
  options.lab.offsite = {
    pushToken = lib.mkOption {
      type = lib.types.functionTo lib.types.str;
      readOnly = true;
      internal = true;
      description = "The uptime kuma push token of an offsite disk's monitor.";
    };
    tool = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      internal = true;
      description = "lab-offsite, for the start page's Offsite card and page.";
    };
  };

  config = {
    lab.offsite.pushToken = d: "lab-${d}";
    lab.offsite.tool = tool;

    # `just backup-offsite` runs it
    environment.systemPackages = [ tool ];
    systemd.tmpfiles.rules = [ "d ${stamps} 0755 root root -" ];

    assertions = [
      {
        # a label is also a job's, a unit's and a mount point's name
        assertion = lib.all (d: builtins.match "[a-z0-9-]+" d != null) cfg.disks;
        message = "settings.offsite.disks: lower-case letters, digits and dashes only";
      }
    ];

    # mounted only when its job asks for it (RequiresMountsFor, from the
    # borgbackup module), and not waited for when the disk is not there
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
            "x-systemd.device-timeout=10s"
          ];
        }
      ) cfg.disks
    );

    services.borgbackup.jobs = lib.listToAttrs (
      map (
        d:
        lib.nameValuePair d {
          paths = [ root ];
          exclude = [ "${root}/lost+found" ];
          repo = "${mountPoint d}/borg";
          # the repo dir is made by `just backup-offsite`, not at activation
          removableDevice = true;
          doInit = true;
          encryption = {
            mode = "repokey-blake2";
            passCommand = "cat ${passphrase}";
          };
          # media is mostly compressed already; auto skips what does not shrink
          compression = "auto,zstd";
          # what was added and how much the repo holds, in the job's log
          extraCreateArgs = [ "--stats" ];
          # started by hand, not by a timer
          startAt = [ ];
          prune.keep = cfg.keep;
          # flushed before kuma hears of it, so green means safe to unplug
          postHook = ''
            if [ "$exitStatus" = 0 ]; then
              sync -f ${mountPoint d}
              touch ${stamps}/${d}
              ${push d "status=up&msg=backed%20up%2C%20safe%20to%20unplug"}
            else
              ${push d "status=down&msg=backup%20failed%2C%20see%20journalctl%20-u%20borgbackup-job-${d}"}
            fi
          '';
        }
      ) cfg.disks
    );

    # unmounted once the job is done, so the disk can be pulled. --no-block:
    # the mount is required by this very unit, which is still stopping. the
    # path, not the unit's name: systemd would unescape the \x2d in that
    systemd.services = lib.listToAttrs (
      map (
        d:
        lib.nameValuePair "borgbackup-job-${d}" {
          serviceConfig.ExecStopPost = "${config.systemd.package}/bin/systemctl --no-block stop ${mountPoint d}";
          # the module allows writing to the repo and borg's own dirs only
          serviceConfig.ReadWritePaths = [ stamps ];
        }
      ) cfg.disks
    );
  };
}
