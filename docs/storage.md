# Storage and power

## Storage

Storage (`modules/storage.nix`): two 4 TB disks as one mdadm RAID1
mirror, ext4 at `/mnt/storage`, directories from `storage.dirs`. Assembly is
by homehost and the mount is by filesystem label, so no disk, UUID or
`/dev/mdN` appears in the repo and the config holds before the array exists:
`mdadm --create ... --homehost=lab --name=storage` over one `FD00` partition
per disk, then `mkfs.ext4 -L storage`. The mount is `nofail`, and every unit
that writes there waits on it with `RequiresMountsFor` rather than risk
building a tree on the SSD - Jellyfin included, because a library scan against
an unmounted array empties the library.

One rule holds the tree together: every service that touches it is in `lab`,
writes with `UMask=0002`, and the directories carry setgid plus a default
`g::rwX` ACL, which is what makes the creating process's umask irrelevant.
`storage-dirs` re-asserts that on every boot. It covers the directories, not
their contents - `cp -a`, `rsync -a` or a copy made as root re-apply the
source modes - so the unit also holds a recursive repair, guarded by a stamp
in `/mnt/storage/.storage-dirs` that hashes the directory list and owner.
Change `storage.dirs` and the next boot walks the array once, then never
again; `just fix-perms` forces that pass by hand.

Health and power: `just storage` prints array state and whether the disks are
spinning, `mdmonitor` logs a degraded array through `systemd-cat`, `smartd`
warns about a dying disk, and `mdraid-scrub` read-checks the mirror on the
first Saturday (`storage.scrubOnCalendar`). A udev rule sets the 30-minute ATA
standby timer on whichever devices carry the RAID superblock, so no serial is
hardcoded; a USB bridge that rejects the command is ignored and the
enclosure's own idle timer takes over. Jellyfin's libraries still have to be
pointed at `/mnt/storage/{Movies,Music,Shows,YouTube}` by hand in its dashboard.

## Disks asleep

Everything runs all the time and answers immediately. The power saving sits
one level down instead: the two 4 TB disks park after 30 idle minutes
(`storage.standbyMinutes`), which is worth about 6 W against the ~1 W the
idle services cost. Only the SSD stays awake, and Pi-hole - the one service
that runs constantly - lives entirely on it, so DNS never waits for a disk.

The first read from a sleeping array waits five to ten seconds for spin-up.
What wakes the disks: opening Immich, Jellyfin, Audiobookshelf, Nextcloud,
Paperless or BookOrbit; the
08:00 Nextcloud preview run, and the Immich library scan and the ytdl-sub
run that share its window; the Sunday 05:30 backup; the first-Saturday scrub and the Paperless sanity check that
rides along with it; and any `just switch` that changes `smartd`,
because smartd spins both disks up when it starts. Nothing else should -
`smartd` polls with `-n standby,q` so it skips a parked disk silently, and
Nextcloud's `files_no_background_scan` stops cron from walking the array.
