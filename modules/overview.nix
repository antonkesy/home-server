{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

let
  inherit (settings) domain subdomains ports;
  fqdn = name: "${subdomains.${name}}.${domain}";
  host = fqdn "overview";

  # what the page lists, in order; keys are those of settings.subdomains.
  # one without a subdomain says where its card leads instead: href, and
  # where, the text in place of the subdomain
  groups = [
    {
      title = "Media";
      services = [
        {
          key = "jellyfin";
          name = "Jellyfin";
          about = "Movies, shows, music, YouTube";
          color = "#7b5cd6";
        }
        {
          key = "immich";
          name = "Immich";
          about = "Photos and the phone's camera roll";
          color = "#3d7de0";
        }
        {
          key = "audiobookshelf";
          name = "Audiobookshelf";
          about = "Audiobooks and podcasts";
          color = "#c7802c";
        }
        {
          key = "bookOrbit";
          name = "BookOrbit";
          about = "Ebooks, Kobo sync";
          color = "#2f9e8f";
        }
        {
          key = "musicGrabber";
          name = "MusicGrabber";
          about = "Search a song, download it into Music";
          color = "#d0457a";
        }
        {
          key = "metube";
          name = "MeTube";
          about = "Paste a video link, download it into YouTube";
          color = "#d23b2f";
        }
      ];
    }
    {
      title = "Files";
      services = [
        {
          key = "nextcloud";
          name = "Nextcloud";
          about = "Every share on the array";
          color = "#1f7fc4";
        }
        {
          key = "paperless";
          name = "Paperless-ngx";
          about = "Scanned documents, searchable";
          color = "#3f8f4f";
        }
        {
          key = "yass";
          name = "YASS";
          about = "Scan paper, save into Paperless";
          color = "#b0569a";
        }
        {
          key = "microbin";
          name = "MicroBin";
          about = "Paste text or a file, open it on another machine";
          color = "#5c7a3a";
        }
        {
          key = "convertx";
          name = "ConvertX";
          about = "Images, video, audio, documents into another format";
          color = "#a8642a";
        }
      ];
    }
    {
      title = "Code";
      services = [
        {
          key = "forgejo";
          name = "Forgejo";
          about = "Git repositories, issues, actions";
          color = "#d4612a";
        }
      ];
    }
    {
      title = "Home & network";
      services = [
        {
          key = "homeAssistant";
          name = "Home Assistant";
          about = "Devices and automations";
          color = "#1c9ad6";
        }
        {
          key = "matter";
          name = "Matter";
          about = "Matter devices, paired from Home Assistant";
          color = "#4b5bb5";
          # no ui of its own (modules/matter.nix)
          href = "https://${fqdn "homeAssistant"}/config/integrations/integration/matter";
          where = "via ${fqdn "homeAssistant"}";
        }
        {
          key = "zigbee";
          name = "Zigbee";
          about = "Zigbee devices, through a USB dongle";
          color = "#c9952b";
          # zha, inside home assistant (modules/home-assistant.nix)
          href = "https://${fqdn "homeAssistant"}/config/integrations/integration/zha";
          where = "via ${fqdn "homeAssistant"}";
        }
        {
          key = "thread";
          name = "Thread";
          about = "Thread devices, through a USB dongle";
          color = "#3c8d7a";
          # the border router has no ui of its own (modules/thread.nix)
          href = "https://${fqdn "homeAssistant"}/config/thread";
          where = "via ${fqdn "homeAssistant"}";
        }
        {
          key = "bluetooth";
          name = "Bluetooth";
          about = "BLE devices for Home Assistant";
          color = "#2a6dd4";
          href = "https://${fqdn "homeAssistant"}/config/integrations/integration/bluetooth";
          where = "via ${fqdn "homeAssistant"}";
        }
        {
          key = "speedtestTracker";
          name = "Speedtest Tracker";
          about = "Internet speed over time";
          color = "#1f8fa6";
        }
        {
          key = "pihole";
          name = "Pi-hole";
          about = "LAN DNS and ad blocking";
          color = "#b8323a";
        }
        {
          key = "tailscale";
          name = "Tailscale";
          about = "lab and the LAN from anywhere";
          color = "#4a4f57";
          href = "https://login.tailscale.com/admin/machines";
          where = "login.tailscale.com";
        }
      ];
    }
    {
      title = "Chat";
      services = [
        {
          key = "gamja";
          name = "gamja";
          about = "IRC in the browser, through soju";
          color = "#5a6fb0";
        }
        {
          key = "soju";
          name = "soju";
          about = "IRC bouncer, stays on Libera";
          color = "#8a5a44";
          # irc, not a page (modules/soju.nix); the link opens an irc client
          href = "ircs://${sojuHost}:${toString ports.soju}";
          where = "${sojuHost}:${toString ports.soju}";
        }
      ];
    }
    {
      title = "System";
      services = [
        {
          key = "storage";
          name = "Storage";
          about = "The RAID1 mirror under every share";
          color = "#6a7280";
          # nothing to open; the mirror is `just storage`
          href = null;
          where = settings.storage.root;
        }
        {
          key = "backup";
          name = "Backup";
          about = "Config and secrets, every ${settings.backup.onCalendar}";
          color = "#3f7f86";
          href = "https://${fqdn "nextcloud"}/apps/files/?dir=/${backupShare}";
          where = backupShare;
        }
        {
          key = "offsite";
          name = "Offsite";
          about = "The array onto the external disks, in turn";
          color = "#7a5bb5";
          # its own page here: how each disk stands, and a backup's button
          href = "/offsite.html";
          where = "just backup-offsite";
        }
        {
          key = "uptimeKuma";
          name = "Uptime Kuma";
          about = "Every dot here over time, and alerts";
          color = "#2f9e6a";
        }
        {
          key = "certificate";
          name = "Certificate";
          about = "The *.${domain} wildcard, from Let's Encrypt";
          color = "#5b8c3a";
          href = null;
          where = "acme-renew-${domain}.timer";
        }
      ];
    }
  ];

  # the cards' icons, white on the card's colour: the logo from selfh.st's
  # collection (CC BY 4.0, credited at the foot of the page) where it has one,
  # pinned to a commit and fetched at build time, so a visit asks nothing of
  # the internet; a plain glyph for the rest. a card without one shows its
  # first letter
  iconsCommit = "913c84ccbdd893d25c39c4c43eeb6a21d7f71a26";
  selfhst =
    name: hash:
    pkgs.fetchurl {
      url = "https://raw.githubusercontent.com/selfhst/icons/${iconsCommit}/svg/${name}-light.svg";
      inherit hash;
    };
  glyph =
    name: body:
    pkgs.writeText "${name}.svg" ''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${body}</svg>'';
  icons = {
    jellyfin = selfhst "jellyfin" "sha256-lbOska/VZARe5/ER1GMCIx1pZDAcWgJ4Hd6yswPbPmg=";
    immich = selfhst "immich" "sha256-fRpBuaEkqsOWeo6EPaM5STQyUjFWPKFelym1U0zeB/Y=";
    audiobookshelf = selfhst "audiobookshelf" "sha256-VBWO998cOfumOVSQ3OeEEHzA/4BpGm8bE6Zy8bOY44A=";
    metube = selfhst "metube" "sha256-5UzH3bfzaD1fkELpOJypaR+Eepx7qyw2gIYtvTnj8XQ=";
    microbin = selfhst "microbin" "sha256-HH1i3Ws9DiphXNjC4nxlzlBSSHFu6uG05ysyDGbRq+8=";
    nextcloud = selfhst "nextcloud" "sha256-5X/4L1vRcT0xtZkC86iIAY50y//wDlMRWZWnN4foFXE=";
    paperless = selfhst "paperless-ngx" "sha256-nPpzMTzWyzKO8nhziBMZ8EwMOzNaFLwfx/za4urbriM=";
    forgejo = selfhst "forgejo" "sha256-Un3ClG7lTRrROxL2zO/hw9KjcIiHGWBc6mlYAIrYITA=";
    homeAssistant = selfhst "home-assistant" "sha256-/X643fNSRrjEstR9jtWKBmLon1rYCU9/1lXzGgCGqmc=";
    matter = selfhst "matter" "sha256-Z90/GWCWhgCFok/I2RJauEr1eJmZUqjrv2fM+qcLojw=";
    zigbee = selfhst "zigbee" "sha256-0JEq0xefL1Ewi5eTi8rhLv2QyXwuSGSgmoWXuNl4p6A=";
    thread = selfhst "thread" "sha256-yo0IJUQMNq0b/pSWtVABT9RdSFYOw19ZrLGF1YfKFww=";
    bluetooth = selfhst "bluetooth" "sha256-xKOlYNKO+I8Y899BfNHqlQXpBPMQKINgvi+7alirofQ=";
    speedtestTracker = selfhst "speedtest-tracker" "sha256-cqJ5RGiY6PzNpapAQW/QyeP1KnvIrGhjaWvK44Q+mRQ=";
    pihole = selfhst "pi-hole" "sha256-g7zQhg7Zmmu+pctmHg9DLFcA3BeSjVMyucZwhSR8+PA=";
    tailscale = selfhst "tailscale" "sha256-huVxAFCRyXVCraixmvdaiziJPPJFs7BWJPQPKntOC0Y=";
    uptimeKuma = selfhst "uptime-kuma" "sha256-ew+1AJf/t4h/Fvhsik4li2bBKdLyhDcG9uwNWna2uLs=";
    certificate = selfhst "lets-encrypt" "sha256-3/43T+TEAcf8i1mUmBvE1HEX859Gaq6Ss8wc+ICAK54=";
    # a closed book
    bookOrbit = glyph "bookOrbit" ''<rect x="5" y="3" width="14" height="18" rx="2"/><path d="M9 3v18M12 8h4"/>'';
    # a note
    musicGrabber = glyph "musicGrabber" ''<path d="M9 18V5l10-2v11"/><circle cx="6" cy="18" r="3"/><circle cx="16" cy="16" r="3"/>'';
    # a sheet going into a scanner
    yass = glyph "yass" ''<rect x="3" y="12" width="18" height="7" rx="2"/><path d="M7 12V5h10v7M7 15.5h6"/>'';
    # one arrow there, one back
    convertx = glyph "convertx" ''<path d="M4 8h15l-4-4M20 16H5l4 4"/>'';
    # a speech bubble
    gamja = glyph "gamja" ''<path d="M4 5h16v11H9l-5 4z"/>'';
    # irc's channel sign
    soju = glyph "soju" ''<path d="M10 4 8 20M16 4l-2 16M5 9h15M4 15h15"/>'';
    # a stack of disks
    storage = glyph "storage" ''<ellipse cx="12" cy="5" rx="8" ry="3"/><path d="M4 5v14c0 1.7 3.6 3 8 3s8-1.3 8-3V5M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3"/>'';
    # an archive box
    backup = glyph "backup" ''<path d="M3 4h18v4H3zM5 8v12h14V8M10 12h4"/>'';
    # a disk, and what goes onto it
    offsite = glyph "offsite" ''<rect x="3" y="13" width="18" height="7" rx="2"/><path d="M12 3v7M8.5 6.5 12 10l3.5-3.5M7 16.5h.01"/>'';
  };

  # Backups/lab: the backup dir as nextcloud names it, an external storage per
  # top-level directory of the array
  backupShare = lib.removePrefix "${settings.storage.root}/" settings.backup.dir;

  # what /up/<key> runs for a card with no http of its own: exit 0 is up, and
  # what it prints is shown on the card. none of them touches the array's
  # disks, which would wake them on every visit
  certDir = config.security.acme.certs.${domain}.directory;
  checks = {
    # zha keeps the radio's serial port open for as long as it runs
    zigbee = ''
      pid=$(systemctl show -p MainPID --value home-assistant.service)
      if [ "$pid" = 0 ]; then
        echo "home assistant is not running"
        return 1
      fi
      for fd in /proc/"$pid"/fd/*; do
        t=$(readlink "$fd" || true)
        case $t in
          /dev/ttyUSB* | /dev/ttyACM*)
            echo "radio open at $t"
            return 0
            ;;
        esac
      done
      echo "no radio open; the dongle is unplugged or zha is not set up"
      return 1
    '';
    # the border router's own role in the network, from its local rest api
    thread = ''
      if ! role=$(curl -sf --max-time 3 http://127.0.0.1:${toString config.services.openthread-border-router.rest.listenPort}/node/state); then
        echo "border router not answering"
        return 1
      fi
      role=''${role//\"/}
      case $role in
        leader | router | child) echo "$role of the network" ;;
        *)
          echo "$role; no network formed yet"
          return 1
          ;;
      esac
    '';
    bluetooth = ''
      out=$(timeout 5 bluetoothctl show 2>&1 || true)
      case $out in
        *"Powered: yes"*) echo "adapter powered" ;;
        *"Powered: no"*)
          echo "adapter off"
          return 1
          ;;
        *)
          echo "no adapter"
          return 1
          ;;
      esac
    '';
    tailscale = ''
      state=$(tailscale status --json 2>/dev/null | jq -r '.BackendState // empty' || true)
      case $state in
        Running) echo "connected" ;;
        NeedsLogin)
          echo "logged out; \`just tailscale-up\`"
          return 1
          ;;
        *)
          echo "''${state:-not running}"
          return 1
          ;;
      esac
    '';
    # sysfs and the mount table only
    storage = ''
      src=$(findmnt -n -o SOURCE --mountpoint ${settings.storage.root} || true)
      if [ -z "$src" ]; then
        echo "not mounted"
        return 1
      fi
      md=/sys/block/''${src##*/}/md
      degraded=$(cat "$md/degraded")
      if [ "$degraded" != 0 ]; then
        echo "degraded, $degraded disk(s) missing"
        return 1
      fi
      echo "$(cat "$md/array_state"), $(cat "$md/raid_disks") disks"
    '';
    # touched by lab-backup on success (modules/backup.nix); weekly, so a
    # day of slack
    backup = ''
      stamp=/var/lib/lab-backup/last-success
      if [ ! -e "$stamp" ]; then
        echo "no backup yet"
        return 1
      fi
      last=$(date -r "$stamp" '+%a %-d %b')
      if [ $(($(date +%s) - $(stat -c %Y "$stamp"))) -gt $((8 * 86400)) ]; then
        echo "last one $last, overdue"
        return 1
      fi
      echo "last one $last"
    '';
    # a disk due or failed is red; one backing up is not (modules/offsite.nix)
    offsite = ''
      ${lib.getExe config.lab.offsite.tool} check
    '';
    # renewal starts 30 days out, so two weeks left means it is failing
    certificate = ''
      cert=${certDir}/fullchain.pem
      if ! issuer=$(openssl x509 -noout -issuer -in "$cert" 2>/dev/null); then
        echo "no certificate"
        return 1
      fi
      until=$(date -d "$(openssl x509 -noout -enddate -in "$cert" | cut -d= -f2)" '+%-d %b %Y')
      case $issuer in
        *minica*)
          echo "self-signed stand-in; \`just acme-token\`"
          return 1
          ;;
      esac
      if ! openssl x509 -noout -checkend $((14 * 86400)) -in "$cert" >/dev/null; then
        echo "expires $until, renewal failing"
        return 1
      fi
      echo "valid until $until"
    '';
  };

  # /stats, the system panel's snapshot; its own script, like lab-backup's
  stats = pkgs.writeShellApplication {
    name = "lab-stats";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.util-linux
      pkgs.jq
    ];
    runtimeEnv.LAB_STORAGE = settings.storage.root;
    text = builtins.readFile ../scripts/lab-stats.sh;
  };

  # /failures, the failures panel's list: what failed over the last week
  failures = pkgs.writeShellApplication {
    name = "lab-failures";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.jq
      config.systemd.package
    ];
    runtimeEnv.LAB_FAILURES_DAYS = 7;
    text = builtins.readFile ../scripts/lab-failures.sh;
  };

  # one connection per request (Accept=yes), the path is the check
  statusSocket = "/run/lab-status.sock";
  status = pkgs.writeShellApplication {
    name = "lab-status";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.util-linux
      pkgs.jq
      pkgs.curl
      pkgs.gnused
      pkgs.openssl
      pkgs.bluez
      config.systemd.package
      config.services.tailscale.package
    ];
    text = ''
      read -r method path _ || exit 0
      # the headers too, or closing on them unread resets the connection.
      # X-Lab marks a request from the start page's own script: another
      # site's page cannot send it without a preflight, which nginx refuses
      lab=""
      while IFS= read -r line && [ -n "''${line%$'\r'}" ]; do
        case ''${line,,} in
          x-lab:*) lab=1 ;;
        esac
      done

      # the client may be gone by the time the answer is ready: the browser
      # cancels a fetch on a reload, nginx on its timeout. nothing to answer
      # then, and no failed unit, which a switch would count against itself
      reply() {
        printf 'HTTP/1.0 %s\r\nContent-Type: %s\r\nCache-Control: no-store\r\n\r\n%s\n' "$@" 2>/dev/null || true
      }

      ${lib.concatStrings (
        lib.mapAttrsToList (key: body: ''
          check_${key}() {
            ${body}
          }
        '') checks
      )}

      key=''${path#/}
      if [ "$key" = stats ]; then
        out=$(${lib.getExe stats})
        reply "200 OK" application/json "$out"
        exit 0
      fi
      if [ "$key" = failures ]; then
        out=$(${lib.getExe failures})
        reply "200 OK" application/json "$out"
        exit 0
      fi
      # one failed unit's log; the name comes url-encoded, and the script
      # only compares it with those that failed
      if [ "''${key%%\?*}" = failure-log ]; then
        unit=""
        case $key in
          *\?unit=*) printf -v unit '%b' "$(sed 's/\\/\\\\/g; s/%/\\x/g' <<<"''${key#*\?unit=}")" ;;
        esac
        out=$(${lib.getExe failures} "$unit")
        reply "200 OK" application/json "$out"
        exit 0
      fi
      if [ "$key" = offsite-status ]; then
        out=$(${lib.getExe config.lab.offsite.tool} status)
        reply "200 OK" application/json "$out"
        exit 0
      fi
      # a backup onto a disk that is set up already; a new one is wiped
      # first, which only `just backup-offsite` does, after asking
      if [ "''${key%%/*}" = offsite-run ]; then
        if [ "$method" != POST ] || [ -z "$lab" ]; then
          reply "403 Forbidden" "text/plain; charset=utf-8" "only the start page's button"
        elif out=$(${lib.getExe config.lab.offsite.tool} start "''${key#offsite-run/}" 2>&1); then
          reply "200 OK" "text/plain; charset=utf-8" "$out"
        else
          reply "409 Conflict" "text/plain; charset=utf-8" "$out"
        fi
        exit 0
      fi
      if ! declare -F "check_$key" >/dev/null; then
        code="404 Not Found"
        out="no such check"
      elif out=$("check_$key" 2>&1); then
        code="200 OK"
      else
        code="503 Service Unavailable"
      fi
      reply "$code" "text/plain; charset=utf-8" "$out"
    '';
  };

  # the uptime panel reads uptime kuma's status page for lab
  # (modules/uptime-kuma.nix), proxied here so the page asks its own host
  kumaStatusPage = config.lab.uptimeKuma.statusPage;
  kumaApi = "http://127.0.0.1:${toString ports.uptimeKuma}/api/status-page";

  sojuHost = config.services.soju.hostName;
  # the ircs port speaks no http, so the dot asks soju's local http socket
  sojuSocket = lib.removePrefix "http+unix://" (
    lib.findFirst (lib.hasPrefix "http+unix://") (throw "soju has no http+unix listener")
      config.services.soju.listen
  );

  listed = lib.concatMap (g: map (s: s.key) g.services) groups;
  missing = lib.subtractLists (listed ++ [ "overview" ]) (lib.attrNames subdomains);

  # what /up/<key> asks; anything below 500 counts as up. nextcloud's port
  # is only nginx's copy of its vhost, so the vhost itself is asked, by
  # Host and SNI on loopback. matter's port is local only, so not in ports.
  # soju answers anything with a 404, which is up; gamja is static files
  # beside soju's websocket, so soju is what can be down. pi-hole's ui is
  # under /admin/, where it sends you on to its login; / is a 404
  upstream =
    key:
    if key == "nextcloud" then
      "https://127.0.0.1/status.php"
    else if key == "matter" then
      "http://127.0.0.1:${toString config.services.matter-server.port}/"
    else if key == "pihole" then
      "http://127.0.0.1:${toString ports.pihole}/admin/"
    else if key == "soju" || key == "gamja" then
      "http://unix:${sojuSocket}:/"
    else if checks ? ${key} then
      "http://unix:${statusSocket}:/${key}"
    else
      "http://127.0.0.1:${toString ports.${key}}/";

  # the port each service still answers on directly, as http://lab:<port>;
  # pi-hole's UI is under /admin; soju's port is ircs, already the card's link
  direct =
    key:
    lib.optionalString (ports ? ${key} && key != "soju") (
      "${settings.hostName}:${toString ports.${key}}" + lib.optionalString (key == "pihole") "/admin"
    );

  # the whole card opens the subdomain; the port is its own link on top. a
  # card whose href is null opens nothing. a check's answer is its own line
  card =
    s:
    let
      link = s.href or "https://${fqdn s.key}";
      title = ''${s.name}<span class="dot checking" title="checking"></span>'';
    in
    ''
      <div class="card" data-key="${s.key}">
        <span class="badge" style="--c: ${s.color}">${
          if icons ? ${s.key} then ''<img src="/icons/${s.key}.svg" alt="">'' else lib.substring 0 1 s.name
        }</span>
        <span class="text">
          ${
            if link == null then
              ''<span class="name">${title}</span>''
            else
              ''<a class="name" href="${link}">${title}</a>''
          }
          <span class="about">${s.about}</span>
          ${lib.optionalString (checks ? ${s.key}) ''<span class="detail"></span>''}
        <span class="links">
          <span>${s.where or (fqdn s.key)}</span>
          ${lib.optionalString (
            direct s.key != ""
          ) ''<a href="http://${direct s.key}">${direct s.key}</a>''}
          </span>
        </span>
      </div>
    '';

  group = g: ''
    <section>
      <h2>${g.title}</h2>
      <div class="grid">
        ${lib.concatMapStrings card g.services}
      </div>
    </section>
  '';

  # the colours, light and dark, and the page's base; every page shares them
  palette = ''
    :root {
      --bg: #f4f5f7; --card: #fff; --fg: #1d2129; --muted: #626a77;
      --line: #e2e5ea; --up: #2f9e5b; --down: #c9433b;
      --fill: #2a78d6; --track: #cde2fb; --warn: #fab219; --crit: #d03b3b;
      color-scheme: light dark;
    }
    @media (prefers-color-scheme: dark) {
      :root {
        --bg: #15171b; --card: #1e2126; --fg: #e8eaee; --muted: #9aa1ad;
        --line: #2c3037; --up: #4cc27c; --down: #e5615a;
        --fill: #3987e5; --track: #0d366b;
      }
    }
    * { box-sizing: border-box; }
    body {
      margin: 0; background: var(--bg); color: var(--fg);
      font: 15px/1.4 system-ui, -apple-system, "Segoe UI", sans-serif;
    }
  '';

  # the browser tab's icon, for every page: a house with a server in it
  favicon = pkgs.writeText "favicon.svg" ''
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">
      <rect width="32" height="32" rx="7" fill="#2a78d6"/>
      <path d="M16 5 4.5 15H8v11h16V15h3.5Z" fill="#fff" stroke="#fff" stroke-width="1.5" stroke-linejoin="round"/>
      <path d="M11 16.5h10M11 22h10" stroke="#2a78d6" stroke-width="3.5" stroke-linecap="round"/>
      <path d="M20.5 16.5h.01M20.5 22h.01" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>
    </svg>
  '';

  page = pkgs.writeTextDir "index.html" ''
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <link rel="icon" type="image/svg+xml" href="/favicon.svg">
    <title>${settings.hostName}</title>
    <style>
      ${palette}
      main { max-width: 1320px; margin: 0 auto; padding: 40px 16px 56px; }
      /* the uptime panel is a column of its own where there is room for it;
         narrower, a line above the cards that opens, and on a phone the
         first thing */
      .layout {
        display: grid; grid-template-columns: 340px minmax(0, 1fr); gap: 32px; align-items: start;
        grid-template-areas: "monitor side" "monitor services";
      }
      .monitor { grid-area: monitor; }
      .services { grid-area: services; }
      .side { grid-area: side; }
      .layout > * > :first-child h2, .layout > * > h2:first-child { margin-top: 0; }
      @media (max-width: 880px) {
        .layout { grid-template-columns: minmax(0, 1fr); grid-template-areas: "side" "monitor" "services"; }
      }
      @media (min-width: 1500px) {
        main { max-width: 1760px; }
        .layout { grid-template-columns: 340px minmax(0, 1fr) 320px; grid-template-areas: "monitor services side"; }
      }
      .panel {
        background: var(--card); border: 1px solid var(--line); border-radius: 12px; padding: 16px;
        display: flex; flex-direction: column; gap: 14px;
      }
      .state { text-transform: none; letter-spacing: 0; font-weight: 400; }
      .meter .row { display: flex; align-items: baseline; gap: 8px; }
      .meter .label { font-weight: 600; }
      .meter .value { margin-left: auto; font-variant-numeric: tabular-nums; }
      .flag { font-size: 12px; color: var(--muted); }
      .flag.warn::first-letter { color: var(--warn); }
      .flag.crit::first-letter { color: var(--crit); }
      .track { display: block; height: 8px; margin-top: 6px; border-radius: 4px; background: var(--track); overflow: hidden; }
      .fill { display: block; height: 100%; width: 0; border-radius: 4px; background: var(--fill); transition: width .4s; }
      .fill.warn { background: var(--warn); }
      .fill.crit { background: var(--crit); }
      .sub { margin-top: 4px; color: var(--muted); font-size: 12px; }
      dl { display: grid; grid-template-columns: auto 1fr; gap: 4px 12px; margin: 0; font-size: 13px; }
      dt { color: var(--muted); }
      dd { margin: 0; text-align: right; font-variant-numeric: tabular-nums; white-space: pre; }
      table { width: 100%; border-collapse: collapse; font-size: 13px; }
      th { text-align: left; font-weight: 600; color: var(--muted); padding: 0 0 6px; }
      th button { font: inherit; color: inherit; background: none; border: 0; padding: 0; cursor: pointer; }
      th button:hover { color: var(--fg); }
      td { padding: 5px 0; border-top: 1px solid var(--line); vertical-align: top; }
      td.unit { max-width: 150px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; padding-right: 8px; }
      .num { text-align: right; width: 76px; font-variant-numeric: tabular-nums; }
      .bar { display: block; height: 3px; margin-top: 3px; margin-left: auto; width: 64px; border-radius: 2px; background: var(--line); }
      .bar span { display: block; height: 100%; margin-left: auto; border-radius: 2px; background: var(--fill); }
      .more {
        align-self: flex-start; font: inherit; font-size: 13px; color: var(--muted);
        background: none; border: 0; padding: 0; cursor: pointer; text-decoration: underline dotted;
      }
      header { display: flex; align-items: baseline; gap: 12px; margin-bottom: 28px; }
      h1 { margin: 0; font-size: 28px; letter-spacing: -0.01em; }
      header span { color: var(--muted); }
      h2 {
        margin: 28px 0 12px; font-size: 13px; font-weight: 600;
        text-transform: uppercase; letter-spacing: 0.06em; color: var(--muted);
      }
      .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); gap: 12px; }
      .card {
        position: relative; display: flex; gap: 14px; align-items: flex-start; padding: 16px;
        background: var(--card); border: 1px solid var(--line); border-radius: 12px;
        transition: border-color .15s, transform .15s;
      }
      .card:hover, .card:focus-within { border-color: var(--muted); transform: translateY(-1px); }
      .card a { color: inherit; text-decoration: none; }
      a.name::after { content: ""; position: absolute; inset: 0; border-radius: inherit; }
      .name:focus-visible { outline: none; }
      .badge {
        flex: none; display: grid; place-items: center; width: 42px; height: 42px;
        border-radius: 10px; background: var(--c); color: #fff; font-weight: 700; font-size: 19px;
      }
      .badge img { display: block; width: 26px; height: 26px; }
      footer { margin-top: 40px; text-align: center; font-size: 12px; color: var(--muted); }
      footer a { color: inherit; }
      .text { display: flex; flex-direction: column; min-width: 0; }
      .name { display: flex; align-items: center; gap: 8px; font-weight: 600; font-size: 16px; }
      .about { color: var(--muted); margin-top: 2px; }
      .detail { margin-top: 2px; font-size: 13px; }
      .detail.down { color: var(--down); }
      .links {
        display: flex; flex-direction: column; align-items: flex-start; gap: 2px; margin-top: 6px;
        color: var(--muted); font-size: 12px; font-family: ui-monospace, monospace;
      }
      .links a { position: relative; z-index: 1; text-decoration: underline dotted; }
      .links a:hover { color: var(--fg); }
      .dot { width: 8px; height: 8px; border-radius: 50%; background: var(--line); }
      .dot.up { background: var(--up); }
      .dot.down { background: var(--down); }
      .dot.pending { background: var(--warn); }
      .dot.maintenance { background: var(--fill); }
      /* until the first answer: a turning ring in front of a panel's
         "asking…", and in place of a card's dot */
      @keyframes spin { to { transform: rotate(360deg); } }
      .state.loading::before {
        content: ""; display: inline-block; width: 9px; height: 9px; margin-right: 6px; vertical-align: -1px;
        border: 2px solid var(--line); border-top-color: var(--muted); border-radius: 50%;
        animation: spin .8s linear infinite;
      }
      .dot.checking {
        background: none; border: 2px solid var(--line); border-top-color: var(--muted);
        animation: spin .8s linear infinite;
      }
      @media (prefers-reduced-motion: reduce) {
        .state.loading::before, .dot.checking { animation-duration: 3s; }
      }
      .kuma summary { list-style: none; cursor: pointer; }
      .kuma summary::-webkit-details-marker { display: none; }
      .kuma summary h2 { margin: 0; display: flex; align-items: baseline; gap: 8px; }
      .kuma summary h2::after { content: "▸"; margin-left: auto; }
      .kuma[open] summary h2 { margin-bottom: 12px; }
      .kuma[open] summary h2::after { content: "▾"; }
      .kuma:not([open]) summary {
        background: var(--card); border: 1px solid var(--line); border-radius: 12px; padding: 12px 16px;
      }
      .kuma.pinned summary { cursor: default; }
      .kuma.pinned summary h2::after { content: none; }
      .state a { color: inherit; text-decoration: underline dotted; }
      .state a:hover { text-decoration: underline; }
      .state.up { color: var(--up); }
      .state.down { color: var(--down); }
      .state.pending { color: var(--warn); }
      .ugroups { display: flex; flex-direction: column; gap: 6px; font-size: 13px; }
      .ugroups h3 { margin: 0; font-size: 12px; font-weight: 600; color: var(--muted); }
      .ugroups h3:not(:first-child) { margin-top: 8px; }
      .mon { display: flex; align-items: center; gap: 8px; }
      .mon .dot { flex: none; }
      .mname { flex: 0 0 120px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: inherit; text-decoration: none; }
      .mname:hover { text-decoration: underline dotted; }
      .beats { flex: 1; min-width: 0; display: flex; justify-content: flex-end; gap: 1px; height: 14px; overflow: hidden; }
      .beats span { flex: none; width: 3px; border-radius: 1px; background: var(--up); }
      .beats .down { background: var(--down); }
      .beats .pending { background: var(--warn); }
      .beats .maintenance { background: var(--fill); }
      .upct { flex: none; width: 56px; text-align: right; font-variant-numeric: tabular-nums; color: var(--muted); }
      a.more { text-decoration: underline dotted; }
      /* a panel under uptime's, gone while there is nothing to list */
      .failures h2 { display: flex; align-items: baseline; gap: 8px; flex-wrap: wrap; }
      .failures .panel { gap: 8px; }
      .failures .panel:has(.flist:empty):has(.more[hidden]) { display: none; }
      .flist { display: flex; flex-direction: column; gap: 8px; font-size: 13px; }
      .flist:empty { display: none; }
      .fail { display: flex; align-items: center; flex-wrap: wrap; gap: 2px 8px; }
      .fail .dot { flex: none; }
      .fail .funit { min-width: 0; font-weight: 600; font-family: ui-monospace, monospace; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: inherit; text-decoration: underline dotted; }
      .fail .funit:hover { text-decoration: underline; }
      .fail.failing .funit { color: var(--down); }
      .fail .fwhat { margin-left: auto; color: var(--muted); text-align: right; }
      .fail:not(.failing) .funit { font-weight: 400; color: var(--muted); }
      a.more:hover { color: var(--fg); }
    </style>
    </head>
    <body>
    <main>
      <header><h1>${settings.hostName}</h1><span>${host}</span></header>
      <div class="layout">
        <aside class="monitor" aria-label="System monitor">
          <h2>Resources <span class="state loading">measuring…</span></h2>
          <div class="panel">
            ${lib.concatMapStrings
              (key: ''
                <div class="meter" data-m="${key}" hidden>
                  <div class="row"><span class="label"></span><span class="flag"></span><span class="value"></span></div>
                  <div class="track" role="meter" aria-valuemin="0" aria-valuemax="100"><span class="fill"></span></div>
                  <div class="sub"></div>
                </div>
              '')
              [
                "cpu"
                "mem"
                "swap"
                "disk0"
                "disk1"
              ]
            }
            <dl>
              <dt>Network</dt><dd class="net">–</dd>
              <dt>Up</dt><dd class="uptime">–</dd>
            </dl>
          </div>
          <h2>Who uses what <span class="state loading">measuring…</span></h2>
          <div class="panel">
            <table>
              <thead><tr>
                <th scope="col">Service</th>
                <th scope="col" class="num" title="share of all cores, over the last second"><button type="button" data-sort="cpu" data-label="CPU">CPU</button></th>
                <th scope="col" class="num" title="without the page cache"><button type="button" data-sort="mem" data-label="Memory">Memory</button></th>
              </tr></thead>
              <tbody></tbody>
            </table>
            <button type="button" class="more" hidden></button>
          </div>
        </aside>
        <div class="services">
          ${lib.concatMapStrings group groups}
        </div>
        <div class="side">
          <details class="kuma" data-kuma="https://${fqdn "uptimeKuma"}">
            <summary><h2>Uptime <span class="state loading">asking…</span></h2></summary>
            <div class="panel">
              <div class="ugroups"></div>
              <a class="more" href="https://${fqdn "uptimeKuma"}/status/${kumaStatusPage}">Open the status page</a>
            </div>
          </details>
          <section class="failures" aria-label="Failures">
            <h2>Failures <span class="state loading">asking…</span></h2>
            <div class="panel">
              <div class="flist"></div>
              <button type="button" class="more" hidden></button>
            </div>
          </section>
        </div>
      </div>
      <footer>Icons from <a href="https://selfh.st/icons/">selfh.st/icons</a>, CC BY 4.0</footer>
    </main>
    <script>
      ${builtins.readFile ./overview-monitor.js}
    </script>
    <script>
      ${builtins.readFile ./overview-uptime.js}
    </script>
    <script>
      ${builtins.readFile ./overview-failures.js}
    </script>
    <script>
      // /up/<key> is proxied to the service on this same vhost; a 502 is down
      document.querySelectorAll(".card").forEach(function (card) {
        var dot = card.querySelector(".dot");
        var detail = card.querySelector(".detail");
        function mark(up, text) {
          dot.className = "dot " + (up ? "up" : "down");
          dot.title = up ? "up" : "down";
          if (detail) {
            detail.className = "detail" + (up ? "" : " down");
            detail.textContent = text || (up ? "" : "no answer");
          }
        }
        fetch("/up/" + card.dataset.key, { redirect: "manual", cache: "no-store" })
          .then(function (r) {
            var up = r.type === "opaqueredirect" || r.status < 500;
            // a check answers in plain text; nginx's own 502 page is html
            var own = (r.headers.get("content-type") || "").indexOf("text/plain") === 0;
            if (detail && own) return r.text().then(function (t) { mark(up, t.trim()); });
            mark(up);
          })
          .catch(function () { mark(false); });
      });
    </script>
    </body>
    </html>
  '';

  # the Offsite card's page: how the offsite disks stand, and a backup's
  # button (modules/offsite.nix)
  offsitePage = pkgs.writeTextDir "offsite.html" ''
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <link rel="icon" type="image/svg+xml" href="/favicon.svg">
    <title>Offsite · ${settings.hostName}</title>
    <style>
      ${palette}
      main { max-width: 760px; margin: 0 auto; padding: 40px 16px 56px; }
      header { display: flex; align-items: baseline; gap: 12px; margin-bottom: 28px; }
      h1 { margin: 0; font-size: 28px; letter-spacing: -0.01em; }
      h1 a { color: var(--muted); text-decoration: none; }
      h1 a:hover { color: var(--fg); }
      h2 {
        display: flex; align-items: baseline; gap: 8px;
        margin: 28px 0 12px; font-size: 13px; font-weight: 600;
        text-transform: uppercase; letter-spacing: 0.06em; color: var(--muted);
      }
      .panel {
        background: var(--card); border: 1px solid var(--line); border-radius: 12px; padding: 16px;
        display: flex; flex-direction: column; align-items: flex-start; gap: 10px;
      }
      .state { text-transform: none; letter-spacing: 0; font-weight: 400; }
      .state.up, .good { color: var(--up); }
      .state.down, .bad { color: var(--down); }
      .muted, .hint { color: var(--muted); }
      .line { margin: 0; }
      .hint { font-size: 13px; margin-top: 16px; }
      code { font-family: ui-monospace, monospace; font-size: 13px; }
      @keyframes spin { to { transform: rotate(360deg); } }
      .state.loading::before {
        content: ""; display: inline-block; width: 9px; height: 9px; margin-right: 6px; vertical-align: -1px;
        border: 2px solid var(--line); border-top-color: var(--muted); border-radius: 50%;
        animation: spin .8s linear infinite;
      }
      @media (prefers-reduced-motion: reduce) { .state.loading::before { animation-duration: 3s; } }
      button.run {
        font: inherit; font-weight: 600; color: #fff; background: var(--fill);
        border: 0; border-radius: 8px; padding: 8px 14px; cursor: pointer;
      }
      button.run:disabled { opacity: .6; cursor: default; }
      .track { display: block; align-self: stretch; height: 8px; border-radius: 4px; background: var(--track); overflow: hidden; }
      .fill { display: block; height: 100%; border-radius: 4px; background: var(--fill); transition: width .4s; }
      pre.log {
        align-self: stretch; margin: 0; padding: 10px; overflow-x: auto; font-size: 12px;
        background: var(--bg); border-radius: 8px; color: var(--muted);
      }
      table { width: 100%; border-collapse: collapse; font-size: 14px; }
      th { text-align: left; font-weight: 600; color: var(--muted); padding: 0 8px 6px 0; font-size: 13px; }
      td { padding: 6px 8px 6px 0; border-top: 1px solid var(--line); vertical-align: top; }
      td.disk { font-family: ui-monospace, monospace; white-space: nowrap; }
    </style>
    </head>
    <body>
    <main>
      <header><h1><a href="/">${settings.hostName}</a> / Offsite</h1></header>
      <h2>Now <span class="state loading">asking…</span></h2>
      <div class="panel now"></div>
      <h2>Disks</h2>
      <div class="panel">
        <table class="disks">
          <thead><tr><th scope="col">Disk</th><th scope="col">Last backup</th><th scope="col">Next</th></tr></thead>
          <tbody></tbody>
        </table>
      </div>
      <p class="hint">One disk a month, in turn; each keeps its newest backup and one a month for six months.
        The same from a terminal on lab: <code>just backup-offsite</code>.</p>
    </main>
    <script>
      ${builtins.readFile ./overview-offsite.js}
    </script>
    </body>
    </html>
  '';

  # where a unit in the failures panel leads, ?unit=: its log and what to do
  failurePage = pkgs.writeTextDir "failure.html" ''
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <link rel="icon" type="image/svg+xml" href="/favicon.svg">
    <title>Failure · ${settings.hostName}</title>
    <style>
      ${palette}
      main { max-width: 1100px; margin: 0 auto; padding: 40px 16px 56px; }
      h1 { margin: 0; font-size: 28px; letter-spacing: -0.01em; overflow-wrap: anywhere; }
      h1 a { color: var(--muted); text-decoration: none; }
      h1 a:hover { color: var(--fg); }
      h2 {
        margin: 28px 0 12px; font-size: 13px; font-weight: 600;
        text-transform: uppercase; letter-spacing: 0.06em; color: var(--muted);
      }
      p { margin: 6px 0 0; }
      .about { color: var(--muted); }
      .state.up { color: var(--up); }
      .state.down { color: var(--down); }
      .panel, .run { background: var(--card); border: 1px solid var(--line); border-radius: 12px; padding: 16px; }
      .run { margin-bottom: 12px; }
      .run summary { cursor: pointer; font-weight: 600; }
      .run h3 { margin: 14px 0 0; font-size: 13px; color: var(--muted); }
      .run h3 + pre.log { margin-top: 6px; }
      dl { display: grid; grid-template-columns: auto minmax(0, 1fr); gap: 8px 16px; margin: 0; }
      dt { color: var(--muted); }
      dd { margin: 0; overflow-wrap: anywhere; }
      code { font-family: ui-monospace, monospace; font-size: 13px; user-select: all; }
      pre.log {
        margin: 12px 0 0; padding: 10px; max-height: 60vh; overflow: auto; font-size: 12px;
        background: var(--bg); border-radius: 8px; white-space: pre-wrap; overflow-wrap: anywhere;
      }
    </style>
    </head>
    <body>
    <main>
      <h1><a href="/">${settings.hostName}</a> / <span class="unit"></span></h1>
      <p class="about"></p>
      <p class="state">asking…</p>
      <section class="do" hidden>
        <h2>On ${settings.hostName}, in a terminal</h2>
        <div class="panel"><dl class="commands"></dl></div>
        <h2>Its last failed runs</h2>
        <div class="runs"></div>
      </section>
    </main>
    <script>
      ${builtins.readFile ./overview-failure.js}
    </script>
    </body>
    </html>
  '';

  # the page and its icons, as nginx serves them
  site = pkgs.runCommand "overview" { } ''
    mkdir -p $out/icons
    cp ${page}/index.html ${offsitePage}/offsite.html ${failurePage}/failure.html $out/
    cp ${favicon} $out/favicon.svg
    ${lib.concatStrings (lib.mapAttrsToList (key: icon: "cp ${icon} $out/icons/${key}.svg\n") icons)}
  '';
in
{
  # uptime kuma watches the same cards (modules/uptime-kuma.nix)
  options.lab.overview.cards = lib.mkOption {
    type = lib.types.listOf lib.types.attrs;
    readOnly = true;
    internal = true;
    description = "The start page's cards, in order; each has its /up/<key> check.";
  };

  config = {
    lab.overview.cards = lib.concatMap (g: g.services) groups;

    assertions = [
      {
        assertion = missing == [ ];
        message = "modules/overview.nix lists no card for ${lib.concatStringsSep ", " missing}";
      }
    ];

    # root, for /proc and the tailscale and bluez sockets; nginx alone may ask
    systemd.sockets.lab-status = {
      description = "the start page's checks";
      wantedBy = [ "sockets.target" ];
      socketConfig = {
        ListenStream = statusSocket;
        Accept = true;
        SocketGroup = config.services.nginx.group;
        SocketMode = "0660";
      };
    };
    systemd.services."lab-status@" = {
      description = "one start page check";
      serviceConfig = {
        ExecStart = lib.getExe status;
        StandardInput = "socket";
        StandardOutput = "socket";
        StandardError = "journal";
        RuntimeMaxSec = "30s";
        # a check every few seconds from each open start page; systemd's
        # started and deactivated lines for every one were half the journal.
        # what the script writes to stderr is a warning, so it is still kept,
        # and so is a check that fails
        LogLevelMax = "notice";
        SyslogLevel = "warning";
      };
    };

    # the certificate is modules/proxy.nix's wildcard
    services.nginx.virtualHosts.${host} = {
      useACMEHost = domain;
      forceSSL = true;
      root = site;
      locations =
        lib.listToAttrs (
          map (
            key:
            lib.nameValuePair "= /up/${key}" {
              proxyPass = upstream key;
              # the recommended Host is this vhost's, which would ask the overview
              # itself instead of nextcloud
              recommendedProxySettings = key != "nextcloud";
              extraConfig = ''
                proxy_connect_timeout 3s;
                proxy_read_timeout 10s;
              ''
              + lib.optionalString (key == "nextcloud") ''
                proxy_set_header Host ${fqdn key};
                # not sent; gixy wants the inherited ones named
                proxy_set_header X-Real-IP "";
                proxy_set_header X-Forwarded-For "";
                proxy_set_header X-Forwarded-Proto "";
                proxy_set_header X-Forwarded-Host "";
                proxy_set_header X-Forwarded-Server "";
                proxy_ssl_server_name on;
                proxy_ssl_name ${fqdn key};
              '';
            }
          ) listed
        )
        // {
          "= /stats" = {
            proxyPass = "http://unix:${statusSocket}:/stats";
            extraConfig = ''
              proxy_connect_timeout 3s;
              proxy_read_timeout 10s;
            '';
          };
          "= /failures" = {
            proxyPass = "http://unix:${statusSocket}:/failures";
            extraConfig = ''
              proxy_connect_timeout 3s;
              proxy_read_timeout 10s;
            '';
          };
          # ?unit=, which nginx passes on
          "= /failures/log" = {
            proxyPass = "http://unix:${statusSocket}:/failure-log";
            extraConfig = ''
              proxy_connect_timeout 3s;
              proxy_read_timeout 10s;
            '';
          };
          "= /offsite/status" = {
            proxyPass = "http://unix:${statusSocket}:/offsite-status";
            extraConfig = ''
              proxy_connect_timeout 3s;
              proxy_read_timeout 10s;
            '';
          };
          # the uptime panel: the status page's monitors, and their beats
          "= /uptime/page".proxyPass = "${kumaApi}/${kumaStatusPage}";
          "= /uptime/beats".proxyPass = "${kumaApi}/heartbeat/${kumaStatusPage}";
        }
        // lib.listToAttrs (
          map (
            d:
            lib.nameValuePair "= /offsite/run/${d}" {
              proxyPass = "http://unix:${statusSocket}:/offsite-run/${d}";
              extraConfig = ''
                limit_except POST { deny all; }
                proxy_connect_timeout 3s;
                proxy_read_timeout 10s;
              '';
            }
          ) settings.offsite.disks
        );
    };
  };
}
