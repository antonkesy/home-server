# Just recipes

## Installing

`just install` switches the system and sets the password for user `ak`.
Service passwords are generated on the switch (`gen-secrets`) and kept
across rebuilds. On a new machine run `just hardware` first, or
`just migrate <archive>` (private settings, hardware, install, restore).
Without an archive, write `private.nix` first
([private settings](architecture.md#private-settings)). lab joins the LAN over Wi-Fi:
`just wifi-psk` once, then reserve lab's address for the Wi-Fi card
([network](network.md#wi-fi)); until then a cable does the job. The two data
disks have to be built into the mirror once by hand; see
[storage](storage.md).

## Every recipe

| Recipe                                     | What it does                                                       |
| ------------------------------------------ | ------------------------------------------------------------------ |
| `install`                                  | first switch, then the password for `ak`                           |
| `switch`                                   | build and activate now; no prompts, the passwords stay as they are |
| `update`                                   | build and stage for the next boot                                  |
| `upgrade`                                  | bump nixpkgs, then `update`                                        |
| `build`                                    | build without activating                                           |
| `rollback`                                 | activate the previous generation                                   |
| `clean`                                    | garbage-collect, dropping the generations `rollback` needs         |
| `hardware`                                 | regenerate `hardware-configuration.nix`                            |
| `private-pull`                             | on a workstation: copy lab's private settings here                 |
| `private-restore <archive>`                | take `private.nix` out of an archive, on a new machine             |
| `migrate [archive]`                        | new machine: `private-restore`, `hardware`, `install`, `restore`   |
| `status`                                   | state of every service and timer                                   |
| `logs <unit>`                              | follow one unit's journal                                          |
| `disk`                                     | free space on `/` and the array, the big state directories         |
| `storage`                                  | mirror health and whether the disks are spinning                   |
| `pg-collation`                             | reindex the databases a glibc update left on the old sort order    |
| `check-usb`                                | every USB device in `settings.nix` on its port, at its speed       |
| `thread-radio [firmware]`                  | the Thread dongle's firmware and baud rate; flash a `.gbl` first   |
| `fix-perms`                                | re-run the array-wide ownership and ACL repair                     |
| `backup [dir]`                             | config and secrets archive, to `Backups/lab` by default            |
| `restore [archive]`                        | restore the newest archive, or the given one                       |
| `scan`                                     | index what Nextcloud has not seen yet                              |
| `warm-previews`                            | build missing Nextcloud thumbnails now                             |
| `scan-photos`                              | re-assert the Immich library and scan it                           |
| `youtube`                                  | download new videos now instead of at 08:00                        |
| `youtube-list`                             | print the followed shows, their seasons and URLs                   |
| `youtube-cookies <file>`                   | give ytdl-sub a signed-in YouTube session                          |
| `tailscale-up`                             | join the tailnet; re-run after a restore                           |
| `wifi-psk`                                 | store the Wi-Fi passphrase and reconnect                           |
| `acme-token`                               | store the Hostinger API token, order the certificate               |
| `libera-pw`                                | store the Libera NickServ password, reconnect soju                 |
| `tmp-dns`                                  | public DNS in `/etc/resolv.conf` until the next network change     |
| `passwords`                                | print the generated service passwords                              |
| `set-{pihole,nextcloud,immich,forgejo}-pw` | rotate that service's admin password                               |

`just --list` prints the same. Three things it cannot tell you:
`update` and `upgrade` only stage the next boot, `switch` (and `install`,
which also asks for passwords) are the recipes that switch live, and `clean` drops the generations `rollback` needs.
Garbage collection also runs on its own every Sunday, keeping 30 days.
