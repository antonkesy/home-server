{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

# the array, mirrored onto external disks that leave the flat
# (settings.offsite). a listed disk plugged into lab starts
# lab-offsite@<disk>, which opens it with lab's key, mirrors the array onto
# it and closes it again; the start page's Offsite card says which disk is
# due, how far a backup is, and when it is safe to unplug (modules/overview.nix)

let
  cfg = settings.offsite;

  script =
    name:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [
        pkgs.coreutils
        pkgs.util-linux
        pkgs.cryptsetup
        pkgs.e2fsprogs
        pkgs.rsync
        pkgs.gnugrep
      ];
      runtimeEnv = {
        LAB_OFFSITE_DISKS = lib.concatStringsSep " " cfg.disks;
        LAB_STORAGE = settings.storage.root;
        LAB_STORAGE_DIRS = lib.concatStringsSep " " settings.storage.dirs;
      };
      text = builtins.readFile ../scripts/${name}.sh;
    };

  offsite = script "lab-offsite";
  init = script "lab-offsite-init";
in
{
  assertions = [
    {
      # a label is also a unit's instance name, and udev matches it as is
      assertion = lib.all (d: builtins.match "[a-z0-9-]+" d != null) cfg.disks;
      message = "settings.offsite.disks: lower-case letters, digits and dashes only";
    }
  ];

  environment.systemPackages = [
    offsite
    init
  ];

  # built by CI with the backup scripts, which is what runs shellcheck
  system.build.lab-offsite-scripts = pkgs.symlinkJoin {
    name = "lab-offsite-scripts";
    paths = [
      offsite
      init
    ];
  };

  systemd.services."lab-offsite@" = {
    description = "the array, mirrored onto the offsite disk %i";
    # the key is made by gen-secrets (modules/secrets.nix)
    after = [ "gen-secrets.service" ];
    unitConfig.RequiresMountsFor = [ settings.storage.root ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe offsite} %i";
      # the key, and when each disk was last backed up; the start page reads
      # those without waking the array
      StateDirectory = "lab-offsite";
      # hours for a first run; nothing else on lab waits for it
      TimeoutStartSec = "infinity";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
  };

  # on add only: luksFormat and the like send a change event for the disk,
  # which must not start a backup in the middle of `just offsite-init`
  services.udev.extraRules = lib.concatMapStrings (d: ''
    ACTION=="add", SUBSYSTEM=="block", ENV{ID_FS_TYPE}=="crypto_LUKS", ENV{ID_FS_LABEL}=="${d}", ENV{SYSTEMD_WANTS}+="lab-offsite@${d}.service"
  '') cfg.disks;
}
