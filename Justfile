set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

# private.nix and hardware-configuration.nix, which are not in the repo (docs/architecture.md): on lab, or a workstation's copy
lab_private := "/var/lib/home-server"
private := if path_exists(lab_private / "private.nix") == "true" { lab_private } else { home_directory() / ".config/home-server" }

# arguments: for nixos-rebuild, and for `nix eval`
flake := '--flake "' + justfile_directory() + '#home-server" --override-input private "path:' + private + '"'
settings := '--file "' + justfile_directory() + '/settings.nix" --arg private "import ' + private + '/private.nix"'

_default:
    @just --list

# The private settings have to be there; without them the build would be the template's
_private:
    #!/usr/bin/env bash
    for f in private.nix hardware-configuration.nix; do
      [ -f "{{ private }}/$f" ] && continue
      echo "{{ private }}/$f is missing: see \"Private settings\" in docs/architecture.md" >&2
      exit 1
    done

# Regenerate hardware-configuration.nix for this machine, next to private.nix
hardware:
    #!/usr/bin/env bash
    set -euo pipefail
    [ -d "{{ lab_private }}" ] || sudo install -d -o "$(id -un)" "{{ lab_private }}"
    new=$(sudo nixos-generate-config --show-hardware-config)
    printf '%s\n' "$new" > "{{ lab_private }}/hardware-configuration.nix"

# Run on a workstation: lab's private.nix and hardware-configuration.nix, over the copy here; shows what changes
private-pull:
    #!/usr/bin/env bash
    set -euo pipefail
    dir=~/.config/home-server
    mkdir -p -m 0700 "$dir"
    host=$(nix eval --raw {{ settings }} hostName)
    for f in private.nix hardware-configuration.nix; do
      scp -q "$host:{{ lab_private }}/$f" "$dir/$f.new"
      [ ! -f "$dir/$f" ] || diff -u "$dir/$f" "$dir/$f.new" || true
      mv "$dir/$f.new" "$dir/$f"
    done

# private.nix out of a backup archive, for a new machine; one already there stays
private-restore archive:
    #!/usr/bin/env bash
    set -euo pipefail
    archive={{ quote(archive) }} dir="{{ lab_private }}"
    [ ! -f "$dir/private.nix" ] || { echo "$dir/private.nix is already there, kept"; exit 0; }
    [ -f "$archive" ] || { echo "no $dir/private.nix: give the archive it is in, <host>-<date>.tar.zst" >&2; exit 1; }
    [ -d "$dir" ] || sudo install -d -o "$(id -un)" "$dir"
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' EXIT
    sudo tar --use-compress-program="$(command -v zstd)" -xOf "$archive" --occurrence=1 var/lib/home-server/private.nix > "$tmp"
    install -m 0644 "$tmp" "$dir/private.nix"
    echo "restored $dir/private.nix"

# First switch, then the user password and, until soju has one, the Libera NickServ password
install:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}"
    [ -f "{{ lab_private }}/hardware-configuration.nix" ] || just hardware
    just --justfile "{{ justfile() }}" switch
    user=$(nix eval --raw {{ settings }} user)
    sudo passwd "$user"
    # soju keeps the login across switches; an error (no user or network yet) asks too
    if sudo sojuctl user run "$user" sasl status -network libera 2>/dev/null | grep -q '^SASL PLAIN enabled'; then
      echo "Libera login kept; \`just libera-pw\` changes it"
    else
      just --justfile "{{ justfile() }}" libera-pw
    fi

# Build and activate now; asks for nothing, so it runs unattended (`ssh lab just -f home-server/Justfile switch`)
switch: _private
    sudo nixos-rebuild switch {{ flake }}

# Build and stage for the next boot; nothing changes until a reboot
update: _private
    sudo nixos-rebuild boot {{ flake }}
    @echo "staged for next boot - reboot to apply"

# Build without activating
build: _private
    sudo nixos-rebuild build {{ flake }}

# Bump nixpkgs, then stage for the next boot
upgrade: && update
    nix flake update --flake "{{ justfile_directory() }}"

# Activate the previous generation
rollback:
    sudo nixos-rebuild switch --rollback

# Unit status
status:
    sudo systemctl status --no-pager -n 0 gen-secrets.service mnt-storage.mount storage-dirs.service home-assistant.service matter-server.service otbr-agent.service thread-onlink-route.service jellyfin.service audiobookshelf.service nginx.service nextcloud-setup.service nextcloud-media-watch.service imaginary.service paperless-storage-dirs.service paperless-web.service paperless-consumer.service paperless-scheduler.service paperless-task-queue.service immich-server.service immich-machine-learning.service immich-setup.service tailscaled.service wpa_supplicant.service wifi-watchdog.service podman-pihole.service podman-musicgrabber.service podman-metube.service podman-bookorbit.service bookorbit-setup.service forgejo.service forgejo-setup.service forgejo-runner-lab.service uptime-kuma.service uptime-kuma-setup.service podman-speedtest-tracker.service microbin.service convertx.service soju.service soju-setup.service yass.service pihole-domains.service "acme-renew-$(nix eval --raw {{ settings }} domain).timer" lab-backup.timer ytdl-sub-youtube.timer nextcloud-preview-pregenerate.timer nextcloud-preview-generate.timer || true

# Run on a workstation: a key for lab, its `Host` entry here, the key in authorized_keys and on lab (asks lab's password once)
ssh-key:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}"
    host=$(nix eval --raw {{ settings }} hostName)
    key=~/.ssh/$host
    [ -f "$key" ] || ssh-keygen -t ed25519 -f "$key" -C "$(id -un)@$(uname -n)"
    # by name only; the global agent keys alone would use up MaxAuthTries
    if ! grep -qE "^Host +$host\$" ~/.ssh/config 2>/dev/null; then
      printf '\nHost %s\n  HostName %s\n  Port %s\n  User %s\n  IdentityFile ~/.ssh/%s\n  IdentitiesOnly yes\n' \
        "$host" "$(nix eval --raw {{ settings }} lan.address)" "$(nix eval {{ settings }} ports.ssh)" \
        "$(nix eval --raw {{ settings }} user)" "$host" >> ~/.ssh/config
      chmod 600 ~/.ssh/config
    fi
    # modules/users.nix reads it; the flake only sees tracked files
    pub=$(cat "$key.pub")
    grep -qxF "$pub" authorized_keys || echo "$pub" >> authorized_keys
    git add authorized_keys
    # into ~/.ssh/authorized_keys on lab, so it works before the next rebuild
    ssh-copy-id -i "$key.pub" "$host"
    ssh -o BatchMode=yes "$host" true
    echo "key login works; commit authorized_keys and rebuild, then PasswordAuthentication = false in modules/ssh.nix"

# Join the tailnet (opens a login URL); re-run after a restore
tailscale-up:
    sudo tailscale up
    tailscale status

# Snapshot config + secrets; destination defaults to settings.nix
backup dest="":
    sudo lab-backup "{{ dest }}"

# Restore the newest archive (or the given one)
restore archive="":
    sudo lab-restore "{{ archive }}"

# Back up the array onto the offsite disk in the reader, in the background (ssh can go); progress on the start page's Offsite page. A disk not set up yet needs its name (one of offsite.disks in settings.nix): it is shown and, once the name is typed, wiped first. The device only if more than one spare disk is plugged in
backup-offsite name="" device="":
    #!/usr/bin/env bash
    set -euo pipefail
    name={{ quote(name) }} device={{ quote(device) }}
    read -ra disks < <(nix eval --json {{ settings }} offsite.disks | jq -r 'join(" ")')
    if [ -z "$name" ]; then
      plugged=()
      for d in "${disks[@]}"; do [ -e "/dev/disk/by-label/$d" ] && plugged+=("$d"); done
      case ${#plugged[@]} in
        1) name=${plugged[0]} ;;
        0) if [ -n "$(lab-offsite spare)" ]; then
             echo "a disk not set up yet is in the reader: just backup-offsite <name>, one of ${disks[*]}; it is wiped first" >&2
           else
             echo "no offsite disk plugged in: is it in the reader, is the reader on? (lsblk)" >&2
           fi
           exit 1 ;;
        *) echo "${plugged[*]} are plugged in: just backup-offsite <name>" >&2; exit 1 ;;
      esac
    fi
    printf '%s\n' "${disks[@]}" | grep -qx -- "$name" || { echo "$name is not in offsite.disks in settings.nix" >&2; exit 1; }
    if [ -n "$device" ] || [ ! -e "/dev/disk/by-label/$name" ]; then
      mapfile -t spare < <(lab-offsite spare)
      if [ -z "$device" ]; then
        case ${#spare[@]} in
          0) echo "neither $name nor a spare disk is plugged in: is it in the reader, is the reader on? (lsblk)" >&2; exit 1 ;;
          1) device=${spare[0]} ;;
          *) lsblk -o NAME,TRAN,SIZE,MODEL,SERIAL,FSTYPE,LABEL "${spare[@]}"
             echo "more than one spare disk: just backup-offsite $name /dev/sdX" >&2; exit 1 ;;
        esac
      elif ! printf '%s\n' "${spare[@]}" | grep -qx -- "$device"; then
        echo "$device is not a spare disk: it is in use, or not a whole disk" >&2; exit 1
      fi
      lsblk -o NAME,TRAN,SIZE,MODEL,SERIAL,FSTYPE,LABEL "$device"
      echo
      echo "everything on $device is erased, and it becomes $name"
      read -rp "type $name to go on: " answer
      [ "$answer" = "$name" ] || { echo "nothing done" >&2; exit 1; }
      # its partitions first, then the disk: no old signature is left over
      lsblk -lnpo NAME "$device" | tac | xargs sudo wipefs -aq
      sudo mkfs.ext4 -q -m 0 -L "$name" "$device"
      sudo udevadm settle
      sudo systemctl start "$(systemd-escape -p --suffix=mount "/mnt/offsite/$name")"
      sudo mkdir "/mnt/offsite/$name/borg"
    fi
    sudo lab-offsite start "$name"
    echo "the first time all of the array, some hours; ssh can go"
    echo "progress: https://lab.$(nix eval --raw {{ settings }} domain)/offsite.html, or journalctl -fu borgbackup-job-$name"

# Fresh machine: private settings out of the archive, hardware config, install, restore
migrate archive="":
    #!/usr/bin/env bash
    set -euo pipefail
    # one just each: where private.nix is gets looked up when it starts
    j() { just --justfile "{{ justfile() }}" "$@"; }
    j private-restore {{ quote(archive) }}
    j hardware
    j install
    j restore {{ quote(archive) }}

# Free space on / and the array, then the big directories
disk:
    df -h / /mnt/storage
    sudo du -shxc /var/lib/nextcloud/data /var/lib/immich /var/cache/immich /var/lib/musicgrabber /var/lib/metube /var/lib/bookorbit /var/lib/forgejo /var/lib/private/forgejo-runner /var/lib/private/microbin /var/cache/private/convertx /var/lib/soju /var/cache/jellyfin /var/lib/jellyfin/metadata /var/lib/audiobookshelf/metadata /var/lib/paperless /var/lib/hass /var/lib/pihole /var/lib/redis-nextcloud /var/lib/redis-paperless /var/lib/containers/storage 2>/dev/null || true

# Mirror health and disk power state; "clean" is good, "degraded" needs a disk
storage:
    cat /proc/mdstat
    sudo mdadm --detail /dev/md/storage
    # standby = spun down, active/idle = spinning
    sudo hdparm -C /dev/sda /dev/sdb || true

# Rebuild the indexes of every database whose collation glibc has since changed
pg-collation:
    #!/usr/bin/env bash
    set -euo pipefail
    psql() { sudo -u postgres psql -h /run/postgresql -v ON_ERROR_STOP=1 -qAt "$@"; }
    dbs=$(psql -d postgres -c "SELECT datname FROM pg_database WHERE datallowconn AND datcollversion IS DISTINCT FROM pg_database_collation_actual_version(oid)")
    [ -n "$dbs" ] || { echo "every database matches glibc's collation"; exit 0; }
    for db in $dbs; do
      echo "$db: reindexing"
      # a text index sorted by the old rules can miss rows or let a duplicate past a unique one
      psql -d "$db" -c "REINDEX DATABASE"
      psql -d "$db" -c "ALTER DATABASE \"$db\" REFRESH COLLATION VERSION"
    done

# Every USB device in settings.nix's usb at its port, at its speed, claimed by a driver
check-usb:
    #!/usr/bin/env bash
    set -euo pipefail
    shopt -s nullglob
    sys=/sys/bus/usb/devices
    rd() { cat "$1" 2>/dev/null || true; }
    id() { echo "$(rd "$sys/$1/idVendor"):$(rd "$sys/$1/idProduct")"; }
    # devices only: root hubs are usbN, interfaces carry a colon
    ports=()
    for d in "$sys"/*-*; do [[ $d == *:* ]] || ports+=("${d##*/}"); done
    fail=0 seen=" "
    while IFS=$'\t' read -r name want port speed driver; do
      seen+="$port "
      if [ "$(id "$port")" != "$want" ]; then
        fail=1
        at=$(for p in "${ports[@]}"; do if [ "$(id "$p")" = "$want" ]; then printf ' %s' "$p"; fi; done)
        printf 'FAIL %-20s %s not on %s; %s\n' "$name" "$want" "$port" "$([ -n "$at" ] && echo "found on$at" || echo "not plugged in")"
        continue
      fi
      got=$(rd "$sys/$port/speed")
      if [ "$got" != "$speed" ]; then
        fail=1
        printf 'FAIL %-20s on %s at %s Mb/s, not %s; a slower port or cable\n' "$name" "$port" "$got" "$speed"
        continue
      fi
      # detected = every interface has a driver bound, unless userspace drives it
      [ "$driver" = true ] || { printf 'ok   %-20s on %s at %s Mb/s, no kernel driver\n' "$name" "$port" "$got"; continue; }
      unbound=$(for i in "$sys/$port/$port":*; do [ -e "$i/driver" ] || printf ' %s' "${i##*/}"; done)
      if [ -n "$unbound" ]; then
        fail=1
        printf 'FAIL %-20s on %s, but no driver for%s\n' "$name" "$port" "$unbound"
        continue
      fi
      printf 'ok   %-20s on %s at %s Mb/s\n' "$name" "$port" "$got"
    done < <(nix eval --json {{ settings }} usb | jq -r '.[] | [.name, .id, .port, (.speed | tostring), (if has("driver") then .driver else true end | tostring)] | @tsv')
    # hubs are just the way there
    for p in "${ports[@]}"; do
      [[ $seen == *" $p "* || $(rd "$sys/$p/bDeviceClass") == 09 ]] && continue
      product=$(rd "$sys/$p/product")
      printf 'new  %-20s on %s at %s Mb/s, %s\n' "${product:-?}" "$p" "$(rd "$sys/$p/speed")" "$(id "$p")"
    done
    exit "$fail"

# Which firmware the Thread dongle runs, and at which baud rate; with a .gbl, flash that first
thread-radio firmware="":
    #!/usr/bin/env bash
    set -euo pipefail
    radio=$(nix eval --raw {{ settings }} thread.radio)
    flasher() { sudo nix run nixpkgs#python3Packages.universal-silabs-flasher -- --device "$radio" "$@"; }
    # the agent holds the port; back up whatever happens
    sudo systemctl stop otbr-agent.service
    trap 'sudo systemctl start otbr-agent.service' EXIT
    [ -z "{{ firmware }}" ] || flasher flash --firmware "$(realpath "{{ firmware }}")"
    flasher probe

# Follow one unit, e.g. `just logs podman-pihole`
logs unit:
    sudo journalctl -u "{{ unit }}" -f -n 100

# Force storage-dirs' recursive repair; it normally runs on its own
fix-perms:
    #!/usr/bin/env bash
    set -euo pipefail
    root=$(nix eval --raw {{ settings }} storage.root)
    # dropping the stamp is what makes the next run walk the whole array
    sudo rm -f "$root/.storage-dirs"
    sudo systemctl restart storage-dirs.service
    sudo journalctl -u storage-dirs -n 20 --no-pager

# Index files Nextcloud has not seen (also runs from the watcher)
scan:
    sudo systemctl start --no-block nextcloud-media-scan.service
    sudo journalctl -u nextcloud-media-scan -f -n 50

# Build missing thumbnails now instead of waiting for the nightly run
warm-previews:
    sudo systemctl start --no-block nextcloud-preview-generate.service
    sudo journalctl -u nextcloud-preview-generate -f -n 50

# Re-assert the Immich external library and scan it for new photos
scan-photos:
    sudo systemctl restart --no-block immich-setup.service
    sudo journalctl -u immich-setup -f -n 50

# Download new videos for every show in YouTube/subscriptions.yaml now instead of waiting for the timer
youtube:
    sudo systemctl start --no-block ytdl-sub-youtube.service
    sudo journalctl -u ytdl-sub-youtube -f -n 50

# Every show in YouTube/subscriptions.yaml, its seasons and their URLs
youtube-list:
    #!/usr/bin/env bash
    set -euo pipefail
    f="$(nix eval --raw {{ settings }} ytdlSub.dir)/subscriptions.yaml"
    [ -e "$f" ] || { echo "$f: not there yet; the first run seeds it"; exit 0; }
    yq -o json '. // {}' "$f" | jq -r '
      to_entries[] | (.key | ltrimstr("~")), (.value as $v | $v | keys[]
        | select(test("^s[0-9]+_name$")) | sub("_name$"; "") as $s
        | "  \($s)  \($v[$s + "_name"])  \([$v[$s + "_url"]] | flatten | join(" "))")'

# Install a youtube.com cookies.txt (Netscape format) for ytdl-sub; the file given is left as is
youtube-cookies file:
    sudo install -o ytdl-sub -g ytdl-sub -m 0600 "{{ file }}" /var/lib/ytdl-sub/youtube/cookies.txt
    @echo "installed; delete {{ file }}, it is a signed-in session"

# Store the Wi-Fi passphrase for settings.nix's wifi.ssid, then reconnect
wifi-psk:
    #!/usr/bin/env bash
    set -euo pipefail
    read -rsp "Wi-Fi passphrase: " psk; echo
    # 8 to 63 characters, or the 64-hex-digit key itself
    (( ${#psk} >= 8 && ${#psk} <= 64 )) || { echo "a WPA passphrase is 8 to 63 characters" >&2; exit 1; }
    printf 'psk=%s\n' "$psk" | sudo install -D -m 0640 -g wpa_supplicant /dev/stdin /var/lib/wifi/secrets
    sudo systemctl restart wpa_supplicant.service
    echo "stored; \`ip -br addr\` shows the lease once it is associated"

# Store the Hostinger API token for the wildcard certificate, then order it
acme-token:
    #!/usr/bin/env bash
    set -euo pipefail
    read -rsp "Hostinger API token: " token; echo
    printf 'HOSTINGER_API_TOKEN=%s\n' "$token" | sudo install -m 0600 /dev/stdin /var/lib/acme/hostinger.env
    domain=$(nix eval --raw {{ settings }} domain)
    sudo systemctl start "acme-order-renew-$domain.service"
    sudo journalctl -u "acme-order-renew-$domain" -n 20 --no-pager

# Store the NickServ password soju logs in to Libera with (SASL), then reconnect; empty skips
libera-pw:
    #!/usr/bin/env bash
    set -euo pipefail
    user=$(nix eval --raw {{ settings }} user)
    nick=$(nix eval --json {{ settings }} soju.networks | jq -r '.[] | select(.name == "libera") | .nick')
    read -rsp "NickServ password for $nick on Libera (empty to skip): " pw; echo
    [ -n "$pw" ] || { echo "skipped; \`just libera-pw\` sets it later"; exit 0; }
    # the user and the network have to be there first; the setup is a no-op when they are
    sudo systemctl start soju-setup.service
    sudo sojuctl user run "$user" sasl set-plain -network libera "$nick" "$pw"
    # sasl is only sent on connect
    sudo systemctl restart soju.service
    echo "stored; soju reconnects to Libera with it"

# Garbage-collect; also drops the rollback generations
clean:
    sudo nix-collect-garbage -d

# Public DNS in /etc/resolv.conf until the next network change
tmp-dns:
    sudo bash -c 'echo "nameserver 1.1.1.1" > /etc/resolv.conf'

# 32 random alphanumerics; same pipeline as gen-secrets
_pw:
    @LC_ALL=C head -c 4096 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-32

# Rotate the Pi-hole web password
set-pihole-pw:
    #!/usr/bin/env bash
    set -euo pipefail
    PW="$(just --justfile "{{ justfile() }}" _pw)"
    printf 'FTLCONF_webserver_api_password=%s' "$PW" | sudo install -m 0600 /dev/stdin /var/lib/pihole/pihole.env
    sudo systemctl restart podman-pihole.service
    echo "New Pi-hole password: $PW"

# Rotate the Nextcloud admin password
set-nextcloud-pw:
    #!/usr/bin/env bash
    set -euo pipefail
    PW="$(just --justfile "{{ justfile() }}" _pw)"
    sudo -u nextcloud OC_PASS="$PW" nextcloud-occ user:resetpassword --password-from-env root
    printf '%s' "$PW" | sudo install -m 0600 /dev/stdin /var/lib/nextcloud/admin-pass
    echo "New Nextcloud password: $PW"

# Rotate the Immich admin password
set-immich-pw:
    #!/usr/bin/env bash
    set -euo pipefail
    PW="$(just --justfile "{{ justfile() }}" _pw)"
    s() { nix eval --raw {{ settings }} "$1"; }
    api="http://localhost:$(s ports.immich)/api"
    email="$(s adminEmail)"
    old=$(sudo cat /var/lib/immich/admin-pass)
    token=$(curl -fsS -X POST "$api/auth/login" -H 'Content-Type: application/json' \
      --data "$(jq -n --arg e "$email" --arg p "$old" '{email: $e, password: $p}')" | jq -r .accessToken)
    uid=$(curl -fsS -H "Authorization: Bearer $token" "$api/users/me" | jq -r .id)
    curl -fsS -o /dev/null -X PUT "$api/admin/users/$uid" -H "Authorization: Bearer $token" \
      -H 'Content-Type: application/json' --data "$(jq -n --arg p "$PW" '{password: $p}')"
    printf '%s' "$PW" | sudo install -m 0600 /dev/stdin /var/lib/immich/admin-pass
    echo "New Immich password: $PW"

# Rotate the Forgejo admin password
set-forgejo-pw:
    #!/usr/bin/env bash
    set -euo pipefail
    PW="$(just --justfile "{{ justfile() }}" _pw)"
    user=$(nix eval --raw {{ settings }} user)
    sudo forgejo-admin admin user change-password --username "$user" --password "$PW" --must-change-password=false
    printf '%s' "$PW" | sudo install -m 0600 /dev/stdin /var/lib/forgejo/admin-pass
    echo "New Forgejo password: $PW"

# Print the generated service passwords
passwords:
    #!/usr/bin/env bash
    set -euo pipefail
    show() { printf '%-12s %-6s %s\n' "$1" "$2" "${3:-<not generated>}"; }
    show SERVICE USER PASSWORD
    show nextcloud root "$(sudo cat /var/lib/nextcloud/admin-pass 2>/dev/null || true)"
    show paperless admin "$(sudo cat /var/lib/paperless/admin-pass 2>/dev/null || true)"
    show immich "$(nix eval --raw {{ settings }} adminEmail)" "$(sudo cat /var/lib/immich/admin-pass 2>/dev/null || true)"
    show pihole - "$(sudo cut -d= -f2- /var/lib/pihole/pihole.env 2>/dev/null || true)"
    show soju "$(nix eval --raw {{ settings }} user)" "$(sudo cat /var/lib/soju/admin-pass 2>/dev/null || true)"
    show bookorbit "$(nix eval --raw {{ settings }} adminEmail)" "$(sudo cat /var/lib/bookorbit/admin-pass 2>/dev/null || true)"
    show forgejo "$(nix eval --raw {{ settings }} user)" "$(sudo cat /var/lib/forgejo/admin-pass 2>/dev/null || true)"
    show speedtest "$(nix eval --raw {{ settings }} adminEmail)" "$(sudo cat /var/lib/speedtest-tracker/admin-pass 2>/dev/null || true)"
    show uptime-kuma "$(nix eval --raw {{ settings }} user)" "$(sudo cat /var/lib/private/uptime-kuma/admin-pass 2>/dev/null || true)"
    show microbin admin "$(sudo cut -d= -f2- /var/lib/private/microbin/microbin.env 2>/dev/null || true)"
    show offsite - "$(sudo cat /var/lib/offsite/passphrase 2>/dev/null || true)"
