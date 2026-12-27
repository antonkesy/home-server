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

External disks that live somewhere else get the whole array, in turn, as
[borg](https://borgbackup.readthedocs.io/) repos, one per disk, backed up from
[Borg UI](https://github.com/karanhudia/borg-ui) at
[borg.antonkesy.de](https://borg.antonkesy.de) (`modules/offsite.nix`,
`offsite` in `settings.nix`). Encrypted (`repokey-blake2`), deduplicated: a
run after the first only adds what changed, and a file deleted on the array
is still in the older archives until they are pruned.

The reminder is Uptime Kuma: a push monitor per disk, _Offsite: <disk>_ in
the start page's uptime list. A disk not backed up for its turn (`everyDays`
times the number of disks, 60 days with two) turns red: that is the one to
plug in. A finished backup turns it green.

A backup: plug the disk into the reader on lab, open Borg UI, run the disk's
backup plan. The disk is mounted when Borg UI opens it, and unmounted a
minute or two after the backup: unplug it once the monitor is green and
`findmnt -t ext4` lists no `/mnt/offsite` (not `findmnt /mnt/offsite/<disk>`,
which opens the disk again).

### A new disk

1. Plug it in and run `just offsite-init offsite-a`, with a name from
   `offsite.disks`. It looks for the one disk that is not the system disk,
   not one of the array's and not mounted, shows its model, serial, size
   and what is on it, and asks for the name before it **erases** it. It
   formats it ext4, labelled with the name, and makes the repo's directory.
   With two such disks plugged in it lists them and wants the device too:
   `just offsite-init offsite-a /dev/sdX`.
2. In Borg UI, _Repositories_, a new local repository at
   `/offsite/offsite-a/borg`, encryption `repokey-blake2`, the passphrase
   from `just passwords` (`offsite`): the same passphrase for every disk.
3. A backup plan into it: source `/local/storage` (the array, read-only),
   exclude `/local/storage/lost+found`, compression `auto,zstd`; prune to
   keep 6 monthly; no schedule, it runs from the button.
4. A post-backup script on the plan, for the reminder (the disk's name in
   the URL):

   ```bash
   s=up
   [ "$BORG_UI_BACKUP_STATUS" = failure ] && s=down
   curl -fsS -m 10 -o /dev/null \
     "http://host.containers.internal:3001/api/push/lab-offsite-a?status=$s&msg=$BORG_UI_BACKUP_STATUS"
   ```

5. Run the plan. The first run copies the whole array, some hours.

A disk more is a name more in `offsite.disks` (its Kuma monitor), then
`just switch`, then the steps above.

Borg UI's first login is `admin` with the password from `just passwords`;
it asks for a new one at once. Answer _No thanks_ to its analytics
question; its licence check and the backend's error reports are off
(`modules/offsite.nix`). Its database, with the repos, plans and scripts,
is in the weekly archive (`/var/lib/borg-ui`).

The passphrase is in the weekly archive and in `just passwords` (`offsite`).
Keep it somewhere else too, e.g. a password manager: with lab gone, it is the
only way into the disks. On any machine with borg:

```bash
sudo mount /dev/disk/by-label/offsite-a /mnt
borg list /mnt/borg                      # asks for the passphrase
borg extract /mnt/borg::<archive> local/storage/Photos
```

## Restore

`just restore [archive]` takes the newest archive in the backup dir, or a
path. It stops the services, extracts over `/var/lib`, recreates the
Nextcloud database, restarts `sshd` with the old host keys and re-runs
`nextcloud-setup`. Restore onto the same or a newer nixpkgs than the archive
(`manifest` inside says which).
