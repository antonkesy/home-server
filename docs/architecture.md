# How lab is put together

## Hardware

```mermaid
flowchart LR
  router["router<br>192.0.2.1<br>reserved address"] -. "Wi-Fi" .- nic["wlan<br>wpa_supplicant"]

  subgraph lab["lab - 192.0.2.29"]
    nic

    subgraph nvme["nvme0n1 - SSD"]
      p1["p1 - vfat<br>/boot"]
      p2["p2 - ext4<br>/ and /nix/store"]
    end

    subgraph disks["2 disks"]
      sda["sda1 - GPT type FD00"]
      sdb["sdb1 - GPT type FD00"]
    end

    md["/dev/md/storage<br>mdadm RAID1<br>homehost lab"]
    ext4["ext4 label storage<br>/mnt/storage"]

    subgraph periph["peripherals"]
      igpu["Intel iGPU<br>QSV transcoding"]
      ble["Bluetooth<br>BLE for Home Assistant"]
      zram["zram swap<br>no swap partition"]
      scn["scanner<br>USB, sane"]
    end
  end

  sda --> md
  sdb --> md
  md --> ext4
```

Building the mirror from blank disks is in [storage](storage.md).

## Software

```mermaid
flowchart TD
  client["LAN client"]

  subgraph fw["open in the firewall"]
    ssh["sshd :22"]
    ts["tailscaled<br>:41641/udp, tailscale0 trusted"]
    ph["pi-hole in podman<br>:53 DNS, :4000 UI"]
    has["home-assistant :8123"]
    ngx["nginx :80, :443<br>*.home.example<br>:8080 nextcloud"]
    ncb["phpfpm-nextcloud<br>imaginary"]
    jfb["jellyfin :8096"]
    abs["audiobookshelf :13378"]
    plb["paperless :28981<br>scheduler, web, consumer, task-queue"]
    imb["immich :2283<br>server, machine-learning"]
    mgb["musicgrabber in podman<br>:38274"]
    mtb["metube in podman<br>:8086"]
    bob["bookorbit in podman<br>:3000"]
    soj["soju :6697 ircs<br>irc.home.example"]
    ysb["yass :8085<br>scanner, no login"]
    mbb["microbin :8087<br>pastebin, no login"]
    cxb["convertx :8089<br>file converter, no login"]
    fjb["forgejo :3030<br>git over sshd :22"]
    ukb["uptime-kuma :3001<br>polls the start page checks<br>and the internet every minute"]
    stb["speedtest-tracker in podman<br>:8765"]
    mts["matter-server<br>:5353, :5540/udp<br>websocket :5580 local only"]
  end

  otb["otbr-agent<br>wpan0 on a USB dongle<br>REST :8081 local only"]
  fjr["forgejo-runner<br>jobs in podman"]

  yts["ytdl-sub-youtube.timer<br>08:00"]

  subgraph ssdg["SSD - /var/lib"]
    pg[("postgresql")]
    rd[("redis")]
    st["paperless db + index<br>immich thumbnails<br>hass, jellyfin, audiobookshelf, pi-hole, bookorbit, metube, soju, forgejo, uptime-kuma, speedtest-tracker, microbin state<br>yass scans, 24 h"]
  end

  subgraph raid["RAID1 - /mnt/storage"]
    med["Movies / Music / Shows<br>Audiobooks / Podcasts / Soundtracks<br>Books / YouTube"]
    pho["Photos<br>Photos/Immich uploads"]
    doc["Documents/Paperless<br>consume + media"]
    arc["Archive"]
    bak["Backups<br>Backups/lab"]
    git["Forgejo<br>repositories + LFS, no share"]
  end

  client --> ssh & ph & has & soj
  soj --> libera["irc.libera.chat"]
  remote["tailnet peer"] --> ts --> client
  client --> ngx
  ngx --> ncb & has & jfb & abs & plb & imb & mgb & mtb & bob & ph & soj & ysb & mbb & cxb & fjb & ukb & stb
  client -.-> jfb & abs & plb & imb & mgb & mtb & bob & ysb & mbb & cxb & fjb & ukb & stb
  ukb --> ngx
  ukb --> st
  ukb & stb --> internet["the internet"]
  stb --> st
  mbb --> st
  mgb --> med
  mtb --> med
  yts --> med
  bob --> pg
  fjb --> pg & st
  fjb --> git
  fjr --> fjb
  bob --> med
  ph --> st
  has --> st
  has --> mts
  mts --> dev["Matter devices<br>on the LAN"]
  has --> otb
  mts --> otb --> tdev["Thread devices"]
  ncb --> pg & rd
  ncb --> med & pho & doc & arc & bak
  jfb --> med
  abs --> med
  abs --> st
  imb --> pg & rd & st
  imb --> pho
  plb --> doc
  ysb --> doc & st
  ysb --> scanner["scanner<br>USB"]
  plb --> st
  tb["lab-backup.timer<br>Sun 05:30"] --> bak
```

Every web UI has its own `https://<name>.home.example` behind nginx,
and each also still answers on its own port (dotted; Nextcloud's is nginx's
own :8080). The array is the only thing that idles out, so
the services on the left of it stay up and the disks on the right go to
sleep. Not drawn are the jobs that wake them on a schedule - `mdraid-scrub`
and the Paperless sanity check on the first Saturday, `lab-backup` on Sunday -
nor `nix-gc`, `nix-optimise` and `fstrim`, which only ever touch the SSD.

## Site settings

Site settings live in `settings.nix`: hostname, ports, storage directories,
timezone. The modules only read them.

## Private settings

The repo is public, so what is personal is not in it: the domain, email, LAN
addresses, region, Wi-Fi name, IRC nick and channels, followed YouTube
channels, DNS lists, the SSH keys that log in, the hardware on USB, and the home itself as Home
Assistant knows it (rooms, doors, lights, plugs, their ids, the electricity
price) are in `private.nix`, which `settings.nix` reads, next to the machine's
`hardware-configuration.nix`. Both are in `/var/lib/home-server` on lab, and
in the weekly backup. The docs write `home.example` and `192.0.2.x` instead.

They are kept out of the repo, not secret on lab: a build copies them into the
Nix store, which every user there can read. Passwords do not belong in them.

- **Change one**: edit `/var/lib/home-server/private.nix` on lab, then
  `just switch`. There is no git history for it, only the weekly archives.
- **On a workstation**, `just private-pull` copies both to
  `~/.config/home-server`, for the recipes that run there.
- **A new setting** also goes into `private.example/private.nix`, the template
  with made-up values.

The flake takes the directory as its input `private`, which is
`private.example` unless overridden; the `just` recipes override it. CI
evaluates the template. A bare `nixos-rebuild` would build it too, and is
stopped before it switches.

## Formatting

Formatting is checked in CI (`nix fmt`).
