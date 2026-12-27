# Backup and restore

`just backup [dir]` writes one `lab-<date>.tar.zst` to
`/mnt/storage/Backups/lab`; `lab-backup.timer` does the same every Sunday
morning and keeps the last eight (`backup` in `settings.nix`). `Backups` is a
Nextcloud external storage like every other directory on the array, so an
archive - and with it the service passwords and the SSH host keys - is one
Nextcloud login away. Inside:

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
- Uptime Kuma: its database without the history - the notifications,
  settings and any monitor added by hand

Not inside: user files, media (YouTube downloads too; each show's download
archive is a dotfile next to its videos), Forgejo's repositories and LFS
objects, Paperless documents, previews, Immich
thumbnails, caches, logs, Home Assistant and Uptime Kuma history. The mirror is what covers those, and it only covers
one disk dying - the archive sits on the same machine as the state it
backs up, so fire, theft or a dead PSU takes both. The [offsite
disks](#offsite-disks) are what does not.
Jellyfin, Audiobookshelf, Paperless, Pi-hole and the Matter server are stopped for the duration of the tar, so
LAN DNS is briefly gone; the copy is compared against the staged archive
after a sync.

## Offsite disks

External disks that live somewhere else get the whole array, in turn
(`modules/offsite.nix`, `offsite` in `settings.nix`). The start page's
_Offsite_ card is the reminder: which disk is due (the one backed up longest
ago, or one never backed up), every `offsite.everyDays` (30) days after the
last backup. Plug that disk into lab and leave it: plugging it in starts
`lab-offsite@<disk>`, the card shows how far it is, and says _safe to
unplug_ once it is done and the disk is closed. A disk plugged in early or
out of turn is backed up all the same. `just offsite-status` prints the
card's line, `just offsite <disk>` runs it again without replugging. A
failed run shows on the card and in the start page's failures, with
`just logs lab-offsite@<disk>`.

Each disk is LUKS2 over the whole disk, labelled with its name, opened by
`/var/lib/lab-offsite/key`, with ext4 inside. The copy is `storage/` on it:
`rsync -aHAX --delete` of `/mnt/storage`, so the group, the setgid bit and the
default ACLs come along, and what was deleted on the array is gone from the
disk after its next run. The disk last backed up a month earlier is what still
has it. Nothing runs if the array is not mounted or a share is missing, so a
broken array never empties a disk. The first run copies everything, about
1.5 TB, for some hours; later ones only what changed.

A new disk: plug it in, find it with `lsblk`, then
`just offsite-init /dev/sdX offsite-a` with a name from `offsite.disks`. That
erases it (it asks for the name first) and refuses the system disk and the
array's. Unplug and plug it in again to fill it. A disk more is a name more in
`offsite.disks`, then `just switch`.

The key is in the weekly archive and in `just passwords` (`offsite`). Keep it
somewhere else too, e.g. a password manager: with lab gone, it is the only way
into the disks. On any Linux machine:

```bash
sudo cryptsetup open /dev/sdX offsite   # the passphrase from `just passwords`
sudo mount /dev/mapper/offsite /mnt
```

## Restore

`just restore [archive]` takes the newest archive in the backup dir, or a
path. It stops the services, extracts over `/var/lib`, recreates the
Nextcloud database, restarts `sshd` with the old host keys and re-runs
`nextcloud-setup`. Restore onto the same or a newer nixpkgs than the archive
(`manifest` inside says which).
