{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

let
  storage = settings.storage.root;
  fqdn = "${settings.subdomains.nextcloud}.${settings.domain}";
  host = settings.hostName;
  port = settings.ports.nextcloud;
  occ = lib.getExe config.services.nextcloud.occ;
  ncfg = settings.nextcloud;

  unknownPreviewDirs = lib.subtractLists settings.storage.dirs ncfg.previewDirs;

  # previewgenerator intersects these with the powers of four below
  # preview_max_x/y, so anything else in the list is silently dropped
  previewSizes = {
    squareSizes = "256";
    widthSizes = "256";
    heightSizes = "256";
  };

  # app config lives in the database, so re-asserted before every run
  assertSizes = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      key: value: "${occ} config:app:set previewgenerator ${key} --value=${lib.escapeShellArg value}"
    ) previewSizes
  );

  # previews land on the SSD; as an ExecCondition a low-disk run is skipped,
  # not failed
  freeSpace = pkgs.writeShellScript "nextcloud-preview-free-space" ''
    free=$(${lib.getExe' pkgs.coreutils "df"} --output=avail --block-size=1G / \
      | ${lib.getExe' pkgs.coreutils "tail"} -n1 \
      | ${lib.getExe' pkgs.coreutils "tr"} -dc '0-9')
    if [ "$free" -lt ${toString ncfg.previewMinFreeGB} ]; then
      echo "only ''${free}G free on /, below ${toString ncfg.previewMinFreeGB}G - skipping"
      exit 1
    fi
  '';

  # OC\Preview\Movie needs ffmpeg; the module puts it on no unit's path
  previewTools = [ pkgs.ffmpeg-headless ];

  # nextcloud folder -> directory on the storage array (modules/storage.nix),
  # as "Local" external storage; the whole tree, lab's own backups included
  mounts = lib.genAttrs settings.storage.dirs (name: "${storage}/${name}");

  # `mount_id_of <name>` and `scan <name>` over one files_external:list call
  mountIdFn = ''
    mounts_json=$(${occ} files_external:list --output=json)
    mount_id_of() {
      jq -r --arg m "/$1" '.[] | select(.mount_point == $m) | .mount_id' <<<"$mounts_json"
    }
    # a directory added to settings.nix but not mounted yet is reported, not
    # failed: the unit that creates it runs first on the next boot
    scan() {
      local id
      id=$(mount_id_of "$1")
      [ -n "$id" ] || { echo "no mount for $1"; return 0; }
      ${occ} files_external:scan "$id"
    }
    option() {
      local id
      id=$(mount_id_of "$1")
      [ -n "$id" ] || { echo "no mount for $1"; return 0; }
      ${occ} files_external:option "$id" "$2" "$3"
    }
  '';

  forEachMount = f: lib.concatStringsSep "\n" (lib.mapAttrsToList f mounts);

  # previewgenerator reads the user back out of the path, so no account name
  # is written down here
  forEachPreviewPath = ''
    paths=()
    while read -r uid; do
      ${lib.concatMapStringsSep "\n" (dir: ''paths+=("--path=/$uid/files/${dir}")'') ncfg.previewDirs}
    done < <(${occ} user:list --output=json | jq -r 'keys[]')
  '';

  # shared by the two preview units. no UMask: thumbnails go to
  # /var/lib/nextcloud, nothing of theirs lands on the array
  previewService = {
    after = [ "nextcloud-external-storage.service" ];
    unitConfig.RequiresMountsFor = [ settings.storage.root ];
    path = previewTools ++ (with pkgs; [ jq ]);
    serviceConfig = {
      Type = "oneshot";
      User = "nextcloud";
      ExecCondition = [
        "${occ} status --exit-code"
        "${freeSpace}"
      ];
      Nice = 10;
      IOSchedulingClass = "idle";
      # a first pass over a photo tree outlives anything shorter
      TimeoutStartSec = "12h";
    };
  };

  # shared by the scan-one and scan-all units below. ordering only: a `wants`
  # would re-run the (oneshot, not RemainAfterExit) external-storage unit on
  # every single scan, and multi-user.target pulls it in at boot anyway
  scanService = {
    after = [ "nextcloud-external-storage.service" ];
    unitConfig.RequiresMountsFor = [ settings.storage.root ];
    path = with pkgs; [ jq ];
    serviceConfig = {
      Type = "oneshot";
      User = "nextcloud";
      ExecCondition = "${occ} status --exit-code";
      # a first scan of the whole array outlives the 90s default
      TimeoutStartSec = "30min";
    };
  };
in
{
  assertions = [
    {
      assertion = unknownPreviewDirs == [ ];
      message = "settings.nextcloud.previewDirs: not in storage.dirs: ${lib.concatStringsSep ", " unknownPreviewDirs}";
    }
  ];

  services.nextcloud = {
    enable = true;
    # one major version per upgrade
    package = pkgs.nextcloud35;
    # the vhost; the certificate is modules/proxy.nix's wildcard
    hostName = fqdn;
    https = true;
    config = {
      # sqlite would park every request behind an occ files:scan
      dbtype = "pgsql";
    };
    # peer auth over the unix socket; also orders setup after postgresql.target
    database.createLocally = true;
    settings = {
      # empty = the host the request came in on, so both vhosts link to
      # themselves. set explicitly because "lab:8080" from before the proxy
      # lingers in config.php: nextcloud writes the override values back there
      overwritehost = "";
      default_phone_region = settings.phoneRegion;
      # cron would otherwise walk the external storages every 15 minutes and
      # keep the disks awake; nextcloud-media-watch sees real changes already
      files_no_background_scan = true;
      # UTC hour for the heavy daily jobs
      maintenance_window_start = 4;
      # the module adds hostName; localhost is occ and the preview units, the
      # rest the plain-http fallback on the port below
      trusted_domains = [
        "localhost"
        host
        "${host}.${settings.lan.domain}"
        settings.lan.address
      ];

      # upstream's imaginary list has no video provider
      enabledPreviewProviders = [
        "OC\\Preview\\Imaginary"
        "OC\\Preview\\ImaginaryPDF"
        # heic/heif comes with imaginary (libvips), so no OC\Preview\HEIC
        "OC\\Preview\\Movie"
        "OC\\Preview\\Krita"
        "OC\\Preview\\MarkDown"
        "OC\\Preview\\TXT"
        "OC\\Preview\\OpenDocument"
      ];
      # default 4096; nothing here has a 4k display
      preview_max_x = 2048;
      preview_max_y = 2048;
      jpeg_quality = 60;
      # MB per preview job
      preview_max_memory = 512;

      # the php-fpm pool sets env[PATH] itself, so a worker never sees
      # systemd.services.phpfpm-nextcloud.path; without this OC\Preview\Movie
      # finds no ffmpeg on the web request path
      preview_ffmpeg_path = lib.getExe pkgs.ffmpeg-headless;
    };
    maxUploadSize = "4G";

    # resizes out of process
    imaginary.enable = true;

    # keep in step with `package` above
    extraApps = {
      inherit (pkgs.nextcloud35Packages.apps) previewgenerator;
    };
    # extraApps on its own switches the app store off; the apps installed by
    # hand are still wanted
    appstoreEnable = true;

    # upstream's sizes are below what nextcloud 35 needs; an overflowing opcache recompiles per request
    phpOptions = {
      # upstream: maxUploadSize, i.e. 4G per worker on a swapless box. uploads are
      # chunked and streamed by nginx, so one preview job is the real cap
      memory_limit = lib.mkForce "1G";
      "opcache.interned_strings_buffer" = "32";
      "opcache.max_accelerated_files" = "25000";
      "opcache.memory_consumption" = "256";
      # the store is read-only
      "opcache.revalidate_freq" = "60";
    };
  };

  # the array is group-writable by setgid + default ACL (modules/storage.nix)
  users.users.nextcloud.extraGroups = [ settings.group ];

  services.nginx.virtualHosts.${fqdn} = {
    useACMEHost = settings.domain;
    forceSSL = true;
  };

  # http://lab:<port> for a client that does not ask pi-hole and so has no
  # name for the vhost above. a copy of it rather than a second listen: the
  # module hardcodes `fastcgi_param HTTPS on`, and nextcloud would then mark its
  # cookies Secure and __Host-, which a browser drops over http. overwrite*
  # stay unset, so links follow whichever of the two was asked
  services.nginx.virtualHosts."${host}-nextcloud" =
    let
      upstream = config.services.nginx.virtualHosts.${fqdn};
    in
    {
      serverName = host;
      listen = [
        {
          addr = "0.0.0.0";
          inherit port;
        }
      ];
      inherit (upstream) root extraConfig;
      locations = lib.mapAttrs (
        _: location:
        location
        // {
          extraConfig =
            lib.replaceStrings [ "fastcgi_param HTTPS on;" ] [ "fastcgi_param HTTPS off;" ]
              location.extraConfig;
        }
      ) upstream.locations;
    };

  systemd.services.phpfpm-nextcloud.path = previewTools;
  systemd.services.nextcloud-cron.path = previewTools;

  # 0002 like paperless (modules/paperless.nix): what nextcloud writes to the
  # array stays writable for ak and the other services. its own state dir is
  # 0750, so nothing there is loosened
  systemd.services.nextcloud-cron.serviceConfig.UMask = "0002";

  # mkForce: the phpfpm module sets 0007 for every pool
  systemd.services.phpfpm-nextcloud.serviceConfig.UMask = lib.mkForce "0002";

  # upstream installs without an admin since adminpassFile went away, so root is
  # seeded here. only when missing: `just set-nextcloud-pw` rotates it after that
  systemd.services.nextcloud-admin = {
    wantedBy = [ "multi-user.target" ];
    after = [ "nextcloud-setup.service" ];
    serviceConfig = {
      Type = "oneshot";
      User = "nextcloud";
      ExecCondition = "${occ} status --exit-code";
      # the file is root's 0600 (modules/secrets.nix)
      LoadCredential = "admin-pass:/var/lib/nextcloud/admin-pass";
    };
    script = ''
      set -euo pipefail

      ${occ} user:info root >/dev/null 2>&1 && exit 0
      OC_PASS=$(<"$CREDENTIALS_DIRECTORY/admin-pass") \
        ${occ} user:add --password-from-env --group admin root
    '';
  };

  # a file share only; photos are immich's (modules/immich.nix). app state
  # lives in the database, so re-asserted every boot
  systemd.services.nextcloud-disable-apps = {
    wantedBy = [ "multi-user.target" ];
    after = [ "nextcloud-setup.service" ];
    serviceConfig = {
      Type = "oneshot";
      User = "nextcloud";
      # skips while uninstalled or in maintenance mode
      ExecCondition = "${occ} status --exit-code";
    };
    script = ''
      set -euo pipefail

      # apps already off or missing are reported, not failed. memories was an
      # extraApp until immich took over (modules/immich.nix); its enabled flag
      # outlives the files
      ${occ} app:disable \
        activity app_api circles comments contactsinteraction dashboard \
        federation files_reminders firstrunwizard memories \
        nextcloud_announcements photos recommendations related_resources \
        support survey_client systemtags user_status weather_status
    '';
  };

  # upstream: 5m
  systemd.timers.nextcloud-cron.timerConfig.OnUnitActiveSec = lib.mkForce "15m";

  # previewgenerator queues only what nextcloud itself wrote, i.e. uploads. a
  # file that arrived on the array and was picked up by a scan never enters that
  # queue - nextcloud-preview-generate below is what covers those
  systemd.services.nextcloud-preview-pregenerate = previewService // {
    description = "build the queued nextcloud previews";
    script = ''
      set -euo pipefail

      ${assertSizes}

      ${occ} preview:pre-generate
    '';
  };

  systemd.timers.nextcloud-preview-pregenerate = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "hourly";
      Persistent = true;
      RandomizedDelaySec = "5min";
      Unit = "nextcloud-preview-pregenerate.service";
    };
  };

  # the array side: everything in previewDirs, however it got there. hours on
  # the first pass, minutes after - a file that has a preview is skipped.
  # `just warm-previews` is the same unit by hand
  systemd.services.nextcloud-preview-generate = previewService // {
    description = "build the missing previews for the photo directories";
    script = ''
      set -euo pipefail

      ${assertSizes}

      df -h /

      ${forEachPreviewPath}

      ${occ} preview:generate-all -vv "''${paths[@]}"

      df -h /
    '';
  };

  systemd.timers.nextcloud-preview-generate = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = ncfg.previewOnCalendar;
      Persistent = true;
      RandomizedDelaySec = "20min";
      Unit = "nextcloud-preview-generate.service";
    };
  };

  # external mounts live in the database, so reconciled on every boot
  systemd.services.nextcloud-external-storage = {
    wantedBy = [ "multi-user.target" ];
    after = [ "nextcloud-setup.service" ];
    path = with pkgs; [ jq ];
    serviceConfig = {
      Type = "oneshot";
      User = "nextcloud";
      ExecCondition = "${occ} status --exit-code";
    };
    script = ''
      set -euo pipefail

      ${occ} app:enable files_external
      ${mountIdFn}

      ${forEachMount (
        name: mount: ''
          if [ -z "$(mount_id_of ${name})" ]; then
            ${occ} files_external:create ${lib.escapeShellArg "/${name}"} local null::null \
              --config datadir=${lib.escapeShellArg mount}
          fi
        ''
      )}

      # the snapshot predates whatever was just created
      mounts_json=$(${occ} files_external:list --output=json)

      # upstream: 0, i.e. nextcloud trusts its index and never looks again. 1
      # re-checks the directory you open, which is what makes a file that
      # arrived past the watcher show up at all. re-asserted, not created-with:
      # an existing mount would never get it otherwise
      ${forEachMount (name: _: "option ${name} filesystem_check_changes 1")}
    '';
  };

  # one mount, started by the watcher below for the tree that changed
  systemd.services."nextcloud-media-scan@" = scanService // {
    description = "index one external storage";
    scriptArgs = "%i";
    script = ''
      set -euo pipefail

      ${mountIdFn}

      scan "$1"
    '';
  };

  # every mount: `just scan`, and once at boot for whatever changed while the
  # watch was down
  systemd.services.nextcloud-media-scan = scanService // {
    description = "index every external storage";
    wantedBy = [ "multi-user.target" ];
    script = ''
      set -euo pipefail

      ${mountIdFn}

      # one bad mount must not cost the others their scan
      ${forEachMount (name: _: ''scan ${name} || echo "scan of ${name} failed"'')}
    '';
  };

  # `just scan` is the repair path for a tree changed while the watch was down
  systemd.services.nextcloud-media-watch = {
    wantedBy = [ "multi-user.target" ];
    after = [ "nextcloud-external-storage.service" ];
    unitConfig.RequiresMountsFor = [ settings.storage.root ];
    path = with pkgs; [ inotify-tools ];
    serviceConfig = {
      # inotifywait exits if a watched directory goes away with the array
      Restart = "always";
      RestartSec = "1min";
    };
    script = ''
      set -euo pipefail

      known=${lib.escapeShellArg " ${lib.concatStringsSep " " (lib.attrNames mounts)} "}
      declare -A pending

      # an event names a file; the scan takes the mount it sits in
      note() {
        local rel top
        rel=''${1#${storage}/}
        top=''${rel%%/*}
        case "$known" in *" $top "*) pending[$top]=1 ;; esac
      }

      # @path prunes paperless' consume dir: it churns on every document eaten,
      # while media/ underneath is exactly what has to be indexed
      inotifywait --monitor --recursive --quiet --format '%w%f' \
        --event close_write --event create --event delete \
        --event moved_to --event moved_from \
        ${lib.escapeShellArgs (lib.attrValues mounts ++ [ "@${settings.paperless.dir}/consume" ])} |
      while read -r changed; do
        note "$changed"
        # collapse a burst, then scan every mount it touched
        while read -r -t 10 more; do note "$more"; done
        for name in "''${!pending[@]}"; do
          echo "changed: $name"
          systemctl start --no-block "nextcloud-media-scan@$name.service"
        done
        pending=()
      done
    '';
  };
}
