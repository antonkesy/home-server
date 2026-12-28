# Home Server - NixOS Configuration

[![check](https://github.com/antonkesy/home-server/actions/workflows/check.yml/badge.svg)](https://github.com/antonkesy/home-server/actions/workflows/check.yml)

`lab` is a small box at home that keeps the smart home, the photos, the media
library, the documents and the files in one place. All of it is declared in
this flake, so the machine can be rebuilt from scratch in an afternoon.

## What runs on it

Start at [lab.antonkesy.de](https://lab.antonkesy.de): it links everything
below, with a dot for whether each one answers.

![The start page at lab.antonkesy.de: lab's CPU, memory and disks with what each service uses on the left, a card per service in the middle, and each one's uptime from Uptime Kuma on the right](docs/start-page.png)

| Service                                           | For                                             |
| ------------------------------------------------- | ----------------------------------------------- |
| [Home Assistant](https://home.antonkesy.de)       | lights, heating, sensors, the vacuum            |
| [Immich](https://photos.antonkesy.de)             | photos, and the phone's camera roll backup      |
| [Jellyfin](https://jellyfin.antonkesy.de)         | movies, shows, music and YouTube                |
| [Audiobookshelf](https://audiobooks.antonkesy.de) | audiobooks and podcasts                         |
| [BookOrbit](https://books.antonkesy.de)           | ebooks, synced to the Kobo                      |
| [Forgejo](https://git.antonkesy.de)               | git repositories, issues and CI                 |
| [Nextcloud](https://cloud.antonkesy.de)           | every folder on the disks, from anywhere        |
| [Paperless-ngx](https://paperless.antonkesy.de)   | scanned documents, searchable                   |
| [YASS](https://scan.antonkesy.de)                 | scan on the Epson, straight into Paperless      |
| [MicroBin](https://paste.antonkesy.de)            | text and small files between machines           |
| [MusicGrabber](https://music.antonkesy.de)        | search a song, download it into the library     |
| [MeTube](https://youtube.antonkesy.de)            | paste a YouTube link, download it               |
| ytdl-sub                                          | followed YouTube channels, as shows in Jellyfin |
| [soju](https://chat.antonkesy.de)                 | IRC that stays connected                        |
| [Pi-hole](https://pihole.antonkesy.de)            | ad blocking and the LAN's names                 |
| Tailscale                                         | all of the above from outside the house         |

The names only resolve at home (through Pi-hole) or over Tailscale; nothing
is open to the internet. Ports, logins and apps per service are in
[docs/services.md](docs/services.md).

## How it fits together

- **An SSD for the system, a mirror for the data.** The services and their
  databases live on the SSD. Media, photos, documents and backups live on
  two 4 TB disks that mirror each other, so one can die without losing
  anything.
- **Quiet when idle.** The disks go to sleep after 30 minutes and only wake
  when something on them is opened, or for the morning jobs at 08:00. The
  first click after that takes a few seconds.
- **One folder tree for everything.** Jellyfin, Immich, Paperless and the
  rest read and write the same folders that Nextcloud shows, so a file added
  by any of them is visible everywhere.
- **Backed up weekly, and offsite monthly.** Every Sunday the settings,
  passwords and databases go into an archive on the mirror. Once a month an
  external disk is due, shown red on the start page's Offsite card; in the
  reader on lab, the card's page or `just backup-offsite` gives it an
  encrypted borg backup of the whole mirror in the background, and says when
  it can be unplugged.

## Install

```bash
nix-shell -p git just
git clone https://github.com/antonkesy/home-server.git && cd home-server
just install
```

On a new machine, `just migrate` does the hardware config, the install and
the restore from the newest backup in one go. The disk mirror and the Wi-Fi
need a one-time setup by hand: see [storage](docs/storage.md) and
[network](docs/network.md#wi-fi).

## Everyday commands

Everything goes through `just`; `just --list` shows all of them.

| Command            | What it does                                  |
| ------------------ | --------------------------------------------- |
| `just switch`      | apply the config now                          |
| `just upgrade`     | update everything, applied at the next reboot |
| `just rollback`    | go back to the previous version               |
| `just status`      | is everything running?                        |
| `just logs <unit>` | follow one service's log                      |
| `just backup`      | make a backup now                             |
| `just passwords`   | print the generated service passwords         |

All of them are in [docs/recipes.md](docs/recipes.md).

## Docs

- [How lab is put together](docs/architecture.md) - hardware and service diagrams
- [Services](docs/services.md) - ports, logins, apps and notes per service
- [Smart home](docs/smart-home.md) - the dashboard, Matter, Thread, Zigbee
- [YouTube](docs/youtube.md) - following channels, skipping sponsors
- [IRC](docs/irc.md) - the bouncer and connecting clients
- [Network](docs/network.md) - Wi-Fi, names, certificates, Tailscale
- [Storage and power](docs/storage.md) - the mirror, permissions, sleeping disks
- [Backup and restore](docs/backup.md) - what is in the archive, and what is not
- [Just recipes](docs/recipes.md) - every command
- [Troubleshooting](docs/troubleshooting.md) - when something breaks
