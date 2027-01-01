# Backup and restore

`just backup [dir]` writes one `lab-<date>.tar.zst` to
`/mnt/storage/Backups/lab`; `lab-backup.timer` does the same every Sunday
morning and keeps the last eight (`backup` in `settings.nix`). `Backups` is a
Nextcloud external storage like every other directory on the array, so an
archive - and with it the service passwords and the SSH host keys - is one
Nextcloud login away. Inside:

- the private settings, `/var/lib/home-server`
- the generated passwords, the SSH host keys
- Nextcloud: `config.php`, installed apps, app data, a Postgres dump
- Immich: a Postgres dump (albums, people, the library index), avatars
- BookOrbit: a Postgres dump (users, reading progress, the library index),
  the secrets, covers
- Paperless: database and secret key (the search index is rebuilt on start)
- Home Assistant: `.storage` (integrations, auth, devices), and a snapshot of ZHA's
  `zigbee.db` (the Zigbee network key and every paired device)
- Matter: the fabric, i.e. every paired device (without it, all of them pair again)
- Thread: the border router's network and its key (without it, every Thread
  device joins again)
- Jellyfin: config, library database, plugins
- Audiobookshelf: config and database (users, progress, libraries), item
  metadata and covers
- Pi-hole: `pihole.toml`, `gravity.db`, `dnsmasq.d`
- Tailscale: the node key, so a restored machine is the same node
- the Wi-Fi passphrase
- the Hostinger API token for the certificate (the certificate itself is
  ordered again)
- MusicGrabber: its database (settings, watched playlists)
- ytdl-sub: `YouTube/subscriptions.yaml`
- Forgejo: a Postgres dump (users, issues, pull requests, keys), its
  secrets, avatars, attachments, packages and Actions logs, the runner's
  registration
- Speedtest Tracker: its database (every result, the settings), the app key
- MicroBin: every paste and its files, the admin password
- Uptime Kuma: its database without the history - the notifications,
  settings and any monitor added by hand

Not inside: user files, media (YouTube downloads too; each show's download
archive is a dotfile next to its videos), Forgejo's repositories and LFS
objects, Paperless documents, previews, Immich
thumbnails, caches, ConvertX's files, logs, Home Assistant and Uptime Kuma history. The mirror is what covers those, and it only covers
one disk dying - the archive sits on the same machine as the state it
backs up, so fire, theft or a dead PSU takes both. The [offsite
disks](#offsite-disks) are what does not.
Jellyfin, Audiobookshelf, Paperless, Pi-hole, MicroBin and the Matter server are stopped for the duration of the tar, so
LAN DNS is briefly gone; the copy is compared against the staged archive
after a sync.

## Offsite disks

External disks that live somewhere else get the whole array, in turn, as
[borg](https://borgbackup.readthedocs.io/) repos: NixOS's own
`services.borgbackup.jobs`, one job per disk (`modules/offsite.nix`,
`offsite` in `settings.nix`). Encrypted by borg (`repokey-blake2`),
deduplicated, so a run after the first only adds what changed, and a file
deleted on the array is still in the older archives: `offsite.keep`, the
newest and one a month for six months.

A backup: put the disk into the reader on lab, then press _Back up
offsite-a now_ on the start page's Offsite card's page
([lab.home.example/offsite.html](https://lab.home.example/offsite.html)),
or on lab

```bash
just backup-offsite
```

Either starts it in the background, so the page or the SSH session can go.
It mounts the disk, backs up `/mnt/storage`, prunes and unmounts it again.
The page shows how far it is (what is on the disk, borg's last lines), and
_safe to unplug_ once it is done; also `journalctl -fu
borgbackup-job-offsite-a`. The state behind the page and the card is
`lab-offsite status` (`scripts/lab-offsite.sh`).

A new disk, or one with something else on it, only from the terminal:
`just backup-offsite offsite-a`, with a name from `offsite.disks`. With no
`offsite-a` plugged in, it looks for the one disk that is not the system
disk, not one of the array's (on USB too) and has nothing mounted, shows its
model, serial, size and what is on it, and **erases** it only once
`offsite-a` is typed; then it formats it ext4 labelled `offsite-a` and starts
the backup, the first time all of the array, about 1.5 TB, some hours. With
two such disks plugged in it lists them and wants the device too:
`just backup-offsite offsite-a /dev/sdX`. The page shows a disk like that and
the command, but has no button for it. A disk more is a name more in
`offsite.disks`, then `just switch`.

The reminder is Uptime Kuma: a push monitor per disk, _Offsite: <disk>_ in
the start page's uptime list. A finished backup pushes, so its disk is
green, with _backed up, safe to unplug_; a disk not backed up for its turn
(`everyDays` times the number of disks, 60 days with two) turns red - that
is the one to plug in. A failed backup pushes red at once, and shows in the
start page's failures.

The passphrase is in the weekly archive and in `just passwords` (`offsite`).
Keep it somewhere else too, e.g. a password manager: with lab gone, it is the
only way into the disks. On any machine with borg:

```bash
sudo mount /dev/disk/by-label/offsite-a /mnt
borg list /mnt/borg                      # asks for the passphrase
borg extract /mnt/borg::<archive> mnt/storage/Photos
```

## Restore

`just restore [archive]` takes the newest archive in the backup dir, or a
path. It stops the services, extracts over `/var/lib`, recreates the
Nextcloud database, restarts `sshd` with the old host keys and re-runs
`nextcloud-setup`. Restore onto the same or a newer nixpkgs than the archive
(`manifest` inside says which).

The private settings are not put back by it, since the system has to be built
from them first: `just private-restore <archive>` takes `private.nix` out of
an archive, and `just migrate <archive>` starts with that. An archive from
before they were in it has none; write `private.nix` from the template then
([private settings](architecture.md#private-settings)).
