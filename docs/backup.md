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
one disk dying - the archive now sits on the same machine as the state it
backs up, so fire, theft or a dead PSU takes both. `just backup /run/media/...`
onto an external disk now and then is the only thing that does not.
Jellyfin, Audiobookshelf, Paperless, Pi-hole and the Matter server are stopped for the duration of the tar, so
LAN DNS is briefly gone; the copy is compared against the staged archive
after a sync.

`just restore [archive]` takes the newest archive in the backup dir, or a
path. It stops the services, extracts over `/var/lib`, recreates the
Nextcloud database, restarts `sshd` with the old host keys and re-runs
`nextcloud-setup`. Restore onto the same or a newer nixpkgs than the archive
(`manifest` inside says which).
