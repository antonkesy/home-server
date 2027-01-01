# Services

| Service           | URL                                                                | Port                                           | Credentials                                                 | Clients                                                                                                                                                                                                                                               |
| ----------------- | ------------------------------------------------------------------ | ---------------------------------------------- | ----------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Home Assistant    | [https://home.home.example](https://home.home.example)             | [http://lab:8123](http://lab:8123)             | set up on first visit                                       | [Home Assistant Companion](https://play.google.com/store/apps/details?id=io.homeassistant.companion.android) (Android); web on desktop                                                                                                                |
| Jellyfin          | [https://jellyfin.home.example](https://jellyfin.home.example)     | [http://lab:8096](http://lab:8096)             | set up on first visit                                       | [Jellyfin](https://play.google.com/store/apps/details?id=org.jellyfin.mobile) or [Findroid](https://github.com/jarnedemeulemeester/findroid) (Android); [Jellyfin Media Player](https://github.com/jellyfin/jellyfin-media-player/releases) (desktop) |
| Audiobookshelf    | [https://audiobooks.home.example](https://audiobooks.home.example) | [http://lab:13378](http://lab:13378)           | set up on first visit                                       | [Audiobookshelf](https://play.google.com/store/apps/details?id=com.audiobookshelf.app) (Android); web on desktop                                                                                                                                      |
| Nextcloud         | [https://cloud.home.example](https://cloud.home.example)           | [http://lab:8080](http://lab:8080)             | `/var/lib/nextcloud/admin-pass` (user `root`)               | [Nextcloud Files](https://play.google.com/store/apps/details?id=com.nextcloud.client) (Android); [Nextcloud Desktop](https://nextcloud.com/install/) (sync client)                                                                                    |
| Paperless-ngx     | [https://paperless.home.example](https://paperless.home.example)   | [http://lab:28981](http://lab:28981)           | `/var/lib/paperless/admin-pass` (user `admin`)              | [Paperless Mobile](https://github.com/astubenbord/paperless-mobile) (Android); web on desktop                                                                                                                                                         |
| Immich            | [https://photos.home.example](https://photos.home.example)         | [http://lab:2283](http://lab:2283)             | `/var/lib/immich/admin-pass` (user `adminEmail`)            | [Immich](https://play.google.com/store/apps/details?id=app.alextran.immich) (Android, backs up the camera roll); web on desktop                                                                                                                       |
| MusicGrabber      | [https://music.home.example](https://music.home.example)           | [http://lab:38274](http://lab:38274)           | none                                                        | web only                                                                                                                                                                                                                                              |
| MeTube            | [https://youtube.home.example](https://youtube.home.example)       | [http://lab:8086](http://lab:8086)             | none                                                        | web only                                                                                                                                                                                                                                              |
| BookOrbit         | [https://books.home.example](https://books.home.example)           | [http://lab:3000](http://lab:3000)             | `/var/lib/bookorbit/admin-pass` (user `adminEmail`)         | web; a Kobo syncs against `APP_URL`                                                                                                                                                                                                                   |
| Forgejo           | [https://git.home.example](https://git.home.example)               | [http://lab:3030](http://lab:3030)             | `/var/lib/forgejo/admin-pass` (user `ak`)                   | web; git over SSH as `forgejo@git.home.example` or HTTPS                                                                                                                                                                                              |
| Uptime Kuma       | [https://uptime.home.example](https://uptime.home.example)         | [http://lab:3001](http://lab:3001)             | `/var/lib/private/uptime-kuma/admin-pass` (user `ak`)       | web; alerts go wherever a notification is set up                                                                                                                                                                                                      |
| Speedtest Tracker | [https://speed.home.example](https://speed.home.example)           | [http://lab:8765](http://lab:8765)             | `/var/lib/speedtest-tracker/admin-pass` (user `adminEmail`) | web only                                                                                                                                                                                                                                              |
| YASS              | [https://scan.home.example](https://scan.home.example)             | [http://lab:8085](http://lab:8085)             | none                                                        | web, installable as an app from the browser                                                                                                                                                                                                           |
| MicroBin          | [https://paste.home.example](https://paste.home.example)           | [http://lab:8087](http://lab:8087)             | none; `/admin` is `admin`, `just passwords`                 | web, `curl`                                                                                                                                                                                                                                           |
| ConvertX          | [https://convert.home.example](https://convert.home.example)       | [http://lab:8089](http://lab:8089)             | none                                                        | web only                                                                                                                                                                                                                                              |
| soju              | `ircs://irc.home.example:6697`                                     | ---------------------------------------------- | `/var/lib/soju/admin-pass` (user `ak`)                      | [gamja](https://chat.home.example) (browser); [Goguma](https://play.google.com/store/apps/details?id=fr.emersion.goguma) (Android); [Halloy](https://halloy.chat) or any IRC client (desktop)                                                         |
| Tailscale         | ------------------------------------------------------------------ | ---------------------------------------------- | `just tailscale-up` once, logs in via browser               | [Tailscale](https://play.google.com/store/apps/details?id=com.tailscale.ipn) (Android); [desktop clients](https://tailscale.com/download)                                                                                                             |
| Pi-hole           | [https://pihole.home.example](https://pihole.home.example)         | [http://lab:4000/admin](http://lab:4000/admin) | `/var/lib/pihole/pihole.env`                                | web only                                                                                                                                                                                                                                              |

[https://lab.home.example](https://lab.home.example) is a start page linking
all of them, by name and by port, with a dot for whether each one answers;
each card has the service's logo from [selfh.st/icons](https://selfh.st/icons/),
pinned to a commit and fetched by hash at build time, or a plain glyph where
there is none (`icons` in `modules/overview.nix`);
`http://lab` lands there too. Its cards are listed in `modules/overview.nix`,
and the build fails if a subdomain has no card. What has no page of its own -
Zigbee, Thread, Bluetooth, Tailscale, the mirror, the backup, the certificate - gets
a card too, its dot from a check on lab (`lab-status.socket`) whose answer is
printed on the card; none of them wakes the disks. On the left, a resources
panel: CPU, memory, swap, disks and network, and which service takes how much
CPU and memory, measured live every five seconds by `scripts/lab-stats.sh`
from the cgroup tree; containers are counted with their `podman-*` service.
On the right, where the screen is wide enough, every Uptime Kuma monitor
with its last checks and its uptime over 24 hours, from its status page
([below](#uptime-kuma)); narrower, one line above the cards - all up, or
which are down - that opens into the same list and stays as it was left.
Above the cards, the failures of the last 7 days, from the journal
(`scripts/lab-failures.sh`): a unit whose last run failed, or that is failed
now, is red, with how often and when; one that ran well since is behind
_Show N recovered_ until it ages out. Its name opens a page with the log of
its last failed runs, their error lines on top, and the commands to look at
it and start it again; that log is open to whoever can open the start page,
without a login. In the uptime line, the name of a monitor that is down opens
it in Uptime Kuma. A switch clears the failed units, so
`systemctl --failed` alone would miss most of them.
The names resolve on the LAN
only, through Pi-hole ([network](network.md#reverse-proxy)). The ports keep working
alongside them (`settings.nix`), for a client that does not use Pi-hole.

`just passwords` prints them; `adminEmail` is the login from `private.nix`.
Nextcloud, Immich, BookOrbit and Forgejo read their file at first setup only;
rotate with `just set-nextcloud-pw`, `just set-immich-pw`,
`just set-forgejo-pw`, and Pi-hole with `just set-pihole-pw`.

## Nextcloud

Nextcloud is trimmed to file sharing: `nextcloud-disable-apps` turns the
stock dashboard, activity, photos and similar apps off on every boot, cron
runs every 15 minutes. `previewgenerator` is the exception - it is an
`extraApp`, so Nix owns its directory and `nextcloud-setup` re-enables it
on every start. Never install or update it from the app store: a newer copy
in `store-apps` shadows the pinned one. Upgrade one major
version at a time (`nextcloud36` only once 35 has migrated).

## Nextcloud previews

Built ahead of time rather than when the browser asks,
which is what made a photo folder crawl. Pre-generating the whole array filled
the SSD once, so it is scoped to `nextcloud.previewDirs` in `settings.nix`;
everything else still gets its thumbnail on first open, just not in bulk. Two
units, because the app only queues what Nextcloud itself wrote:
`nextcloud-preview-pregenerate` drains that queue hourly (uploads), and
`nextcloud-preview-generate` walks `previewDirs` nightly for everything that
arrived on the array some other way. The nightly pass is hours the first time
and minutes after; `just warm-previews` is the same unit by hand. Both skip
while `/` has less than `nextcloud.previewMinFreeGB` free. The cache is
`/var/lib/nextcloud/data/appdata_*/preview`, broken out by `just disk`; a
`.nomedia` file skips a folder.

## How Nextcloud notices a file it did not write

Three ways, because
`files_no_background_scan` keeps cron off the array. Each mount is created
with `filesystem_check_changes 1`, so opening a folder re-checks it - that
is what covers a file the moment you look for it. `nextcloud-media-watch`
maps an inotify event to the mount it happened in and starts
`nextcloud-media-scan@<mount>`, which indexes that one storage; only
Paperless' `consume/` is pruned from the watch, since it churns on every
document eaten. And `nextcloud-media-scan` indexes all of them once at
boot, for whatever changed while the watch was down - `just scan` is the
same unit by hand. A mount that does not exist yet is reported and skipped,
so one gap cannot cost the others their scan.

## Immich

Immich owns the photos. `/mnt/storage/Photos` is an _external library_:
read-only, indexed in place, never copied - the same directory Nextcloud
serves as `Photos`. Uploads from the app land on the array as well, in
`Photos/Immich/<user>/<year>/<month>/`, which is `library/` of Immich's
state dir bind-mounted onto the array; that subtree is excluded from the
external library (`**/Immich/**`) so nothing is imported twice, and the
Nextcloud watcher indexes it like any other write to `Photos`. The only
Immich data on the SSD are thumbnails, transcodes and the database. The
unit writes with `UMask=0002` like everything else on the array, which is
what keeps an upload readable for Nextcloud; the `.immich` marker file in
`Photos/Immich` is Immich's mount check and stays hidden. `immich-setup`
creates the admin and the library over the API on every boot and queues a
scan (`just scan-photos` by hand); between boots Immich's own inotify watch
picks up new files and a daily scan at 08:00 catches the rest, in the
window the preview run already wakes the disks for. Settings are in
`services.immich.settings`, so Administration > Settings is read-only in
the UI. Transcoding is QSV; the machine-learning models unload after five
idle minutes.

## Jellyfin hardware transcoding

Jellyfin hardware transcoding (Intel QuickSync) still has to be
enabled in Dashboard > Playback.

## Jellyfin's library scan and port

Upstream scans the library every 12 hours counted from startup, which wakes
the array at a different hour after every boot. `modules/jellyfin.nix` writes
the scan's trigger on every start instead: once a day at
`jellyfin.libraryScanAt` (08:15), after ytdl-sub, in the window the disks are
already awake for. A change under Dashboard > Scheduled Tasks lasts until the
next restart. The listen port is Jellyfin's own, in `network.xml`;
`ports.jellyfin` only describes it.

## Audiobookshelf

Audiobookshelf (`modules/audiobookshelf.nix`) serves audiobooks and
podcasts from the nixpkgs module, state in `/var/lib/audiobookshelf`. The
libraries - `/mnt/storage/Audiobooks` and `/mnt/storage/Podcasts`
(`audiobookshelf.*Dir`) - are added by hand in Settings > Libraries, as with
Jellyfin. The unit runs in `lab` with `UMask=0002`, so podcast downloads and
covers stored next to the item stay readable for Nextcloud and `ak`. It
watches the libraries with inotify and has no periodic scan of its own, so
it leaves a parked array alone; a podcast library with auto-download on is
the one thing that would wake it on a schedule.

## Paperless

Paperless keeps its documents in `/mnt/storage/Documents/Paperless`
(`paperless.dir`). Drop a scan into `consume/` by any route and inotify picks
it up; unparsable files stay behind there. It keeps
`media/documents/originals` and `media/documents/archive` (the OCR'd PDF/A),
both readable through Nextcloud as long as nothing renames them behind the
database's back. The units run with `UMask=0002` rather than upstream's 0066,
which is what makes a new document readable outside paperless at all -
paperless copies a file's mode along with the file, so the ACL does not cover
this. In exchange `/var/lib/paperless` is pinned to 0700, for the database and
the secret key.

## YASS

YASS (`modules/yass.nix`, from
[antonkesy/YASS](https://github.com/antonkesy/YASS)) runs the Epson DS-530 II
from the browser: _Scan_, fix up the pages, then _Save as…_ downloads the
PDF, or _Save to server_ drops it into Paperless's `consume/`, where it is
picked up like any other scan. _Save to server_ is off in every browser until
it is switched on in that browser's Settings. The scanner is found through
sane's `epsonds` backend (`yass.device`); `scanimage -L` on lab lists it, and
`just check-usb` expects it on `4-3` at USB 3 speed with no kernel driver,
since sane talks to it over libusb. Scans in progress are kept in
`/var/lib/yass/sessions` for 24 hours. There is no login: anyone on the LAN
or the tailnet can scan, see and delete scans.

## MicroBin

MicroBin (`modules/microbin.nix`) at
[https://paste.home.example](https://paste.home.example) passes text and
files between machines: paste or drop it in, then open it on the other one
from _List_, by its link or by the QR code. A paste stays until it is
deleted, unless an expiry is picked (`microbin.defaultExpiry`); a file can be
up to `microbin.maxFileMB` (100 MB), since they are on the SSD and in the
weekly archive. From a terminal, with nothing to install:

```bash
# in ~/.zshrc or ~/.bashrc: text from stdin, or a file; prints the link
paste-lab() {
  local field='content=<-'
  [ $# -eq 0 ] || field="file=@$1"
  curl -sS -F "$field" -o /dev/null -w '%{redirect_url}\n' https://paste.home.example/upload
}

dmesg | paste-lab
paste-lab notes.pdf
# the text alone: /raw/ in place of /upload/ in the link; a file: /file/
curl -s https://paste.home.example/raw/cat-sloth
```

There is no login: anyone on the LAN or the tailnet can read, change and
delete every paste. For a password, set its privacy to _Private_ or _Secret_,
which encrypts it.

## ConvertX

ConvertX (`modules/convertx.nix`) at
[https://convert.home.example](https://convert.home.example) converts files
in the browser: drop one or several of a kind in, pick the format, download
the result. Images, video and audio, documents, ebooks, 3D models and more,
each by the tool made for it (ffmpeg, ImageMagick, LibreOffice, Calibre,
...); where several can do it, the list names them. Nothing leaves lab.

There is no login, but each browser sees only what it uploaded. Uploads and
results are deleted after a day or two (`convertx.keepHours`) and are in no
backup; what should stay is downloaded. An upload takes about twice its size
in memory until it has arrived, so with `convertx.memoryMax` at 6 GB a file
can be about 2 GB. Video is converted on the CPU, behind everything else lab
does.

## MusicGrabber

MusicGrabber (`modules/musicgrabber.nix`) is the "search, tap, done"
path into the music library: a podman container with `/mnt/storage/Music`
mounted as its library, writing `<Artist>/<Album>/<nn - Track>` for albums
and album-attributed singles (`ALBUMS_SUBDIR`/`SINGLES_SUBDIR` are `.`,
`AUTO_ALBUM_SINGLES` on; a single MusicBrainz cannot place goes to
`<Artist>/`) as `ak:lab`, mode 664 (`PUID`, `FILE_PERMISSIONS`; the group id is read with `getent` at
start because NixOS allocates it). Jellyfin's real-time monitoring and the
Nextcloud watcher pick a new file up on their own, so nothing else runs.
The image tag is pinned in `settings.nix` (`musicGrabber.image`); its
state lives on the SSD in `/var/lib/musicgrabber`. Whole albums: Artists
tab or Bulk Import, pick the release; a followed artist pulls new singles
on its own, and new albums too with its "automatically add new albums"
toggle. No login: it is reachable
on the LAN and the tailnet only - set `API_KEY` in the container
environment if that changes. The Jellyfin/Navidrome refresh hooks are off.

## BookOrbit

BookOrbit (`modules/bookorbit.nix`) is the ebook library: a podman
container with `/mnt/storage/Books` mounted as `/books`, read in place -
the files stay where Nextcloud already sees them.
Whatever it writes there (uploads from the web UI, renamed files if that
is turned on) is `ak:lab` through `PUID`/`PGID`, the group id read with
`getent` at start like MusicGrabber. The database is the host Postgres
over its socket, bind-mounted into the container and authenticated by
peer: the server sees uid 1000, an ident map turns that into the
`bookorbit` role, so there is no password. Its extensions (`vector`,
`pg_trgm`, `unaccent`, `uuid-ossp`) are created by `postgresql-setup`,
the way Immich's are. `bookorbit-setup` creates the admin over the
token-gated setup endpoint on every boot (a no-op once it exists); the
token and the JWT secret are generated into
`/var/lib/bookorbit/bookorbit.env` by `gen-secrets`. Covers and the
upload staging area live on the SSD in `/var/lib/bookorbit/data`. The
image tag is pinned in `settings.nix` (`bookOrbit.image`); the container
runs read-only with the capabilities upstream's compose grants and nothing
more. `APP_URL` is `https://books.home.example`, which is what a Kobo gets
told to sync against.

## Forgejo

Forgejo (`modules/forgejo.nix`) is the git forge at
[https://git.home.example](https://git.home.example): repositories, issues,
pull requests, mirrors and Actions. Sign-up is off; `forgejo-setup` creates
the admin `ak` (password in `just passwords`) on every boot, a no-op once it
exists, and other accounts are made by the admin in Site Administration.

- **Git over SSH** goes through lab's own sshd on port 22, as the user
  `forgejo`: `git clone forgejo@git.home.example:ak/<repo>.git`. Add the
  key under Settings > SSH / GPG Keys; Forgejo writes it into
  `/var/lib/forgejo/.ssh/authorized_keys` itself. HTTPS works too, with an
  access token as the password.
- **Where things are.** The repositories and LFS objects are on the mirror,
  in `/mnt/storage/Forgejo` (`forgejo.dir`). That directory is not one of
  `storage.dirs`: it is no Nextcloud share and not in group `lab`, Forgejo
  alone reads it, and Forgejo only starts once the array is mounted. The
  database is the host Postgres; avatars, attachments, packages, Actions
  logs and the search index stay on the SSD in `/var/lib/forgejo`.
- **The disks.** Opening a repository, a push or a pull wakes the array.
  The two jobs that read every repository, the health check (`git fsck`) and
  the mirror updates, run at `forgejo.repoJobsAt` (08:00), in the window the
  disks are already awake for; a pull mirror therefore syncs once a day, and
  a push mirror on every push as well.
- **Actions** run on lab itself: `forgejo-runner-lab` runs one job at a time
  (`forgejo.runner.capacity`) in a podman container, picked by the
  workflow's `runs-on` from `forgejo.runner.labels` - `ubuntu-latest`
  (catthehacker's act image, closest to GitHub's), `debian-latest` and
  `docker` (plain Node). `forgejo-setup` registers the runner once over the
  API and keeps its uuid and token in `/var/lib/forgejo/runner`. Enable
  Actions per repository under Settings > Units. A job container gets
  `git.home.example` pointed at lab, since it does not ask Pi-hole, but not
  the podman socket. The runner itself talks to podman as root, so a
  workflow is as trusted as anything else run on lab: only repositories of
  accounts made here run on it.
- **The CLI** is `sudo forgejo-admin ...`, Forgejo's own command run as the
  service runs it, e.g. `sudo forgejo-admin admin user list`.

## Uptime Kuma

Uptime Kuma (`modules/uptime-kuma.nix`) at
[https://uptime.home.example](https://uptime.home.example) keeps the history
of every dot on the start page and alerts when one goes red. It has one
monitor per start page card, each asking that card's
`https://lab.home.example/up/<key>` every minute, so a service is up for Uptime Kuma
exactly when its dot is green, and the cards with no web page of their own -
the mirror, the backup, the certificate, Zigbee, Thread, Bluetooth,
Tailscale - are watched too. A service is down after two misses in a row, so
a restart during a switch raises no alert.

Five more watch the internet line, from the router out: a ping to the
router (the LAN), pings to one.one.one.one and dns.quad9.net (the line,
its latency as their response time; two providers, so one of them being
down is not taken for the line), a public name resolved through Pi-hole
(DNS) and a page fetched over HTTPS (all of it together). The speed is
Speedtest Tracker's, below.

`uptime-kuma-setup` creates the admin `ak` (password in `just passwords`)
and puts the monitors in line on every switch, over Uptime Kuma's socket
API: a new card gets a monitor, a dropped one loses it, and an edit to one
in the UI is reset. A monitor added by hand in the UI is left alone; one
with the same name as a card is taken over.

It also keeps the status page `lab`, at
[https://uptime.home.example/status/lab](https://uptime.home.example/status/lab),
which the start page reads for its uptime panel (through
`https://lab.home.example/uptime/page` and `/uptime/beats`): the cards'
monitors under _Services_, the internet's under _Internet_, and one added by
hand under _Other_. Its groups are set again on every run, so they are
changed in `modules/uptime-kuma.nix`; its look (title, description, theme)
is the UI's. A monitor added by hand shows up there once the setup runs
again: `sudo systemctl restart uptime-kuma-setup`.

Alerts are the one thing set up by hand: Settings > Notifications, add one
(ntfy, email, Telegram, ...) with **Default enabled** and **Apply on all
existing monitors** ticked. Every monitor made after that gets it too.

## Speedtest Tracker

Speedtest Tracker (`modules/speedtest-tracker.nix`, in podman) at
[https://speed.home.example](https://speed.home.example) runs an Ookla speed
test on `speedtestTracker.schedule` (every two hours) and keeps every
result - download, upload, ping, jitter, packet loss - with charts. lab is
on Wi-Fi, so a result is the line and lab's Wi-Fi together, and a test fills
both for about half a minute. The account is `adminEmail` with the password
in `just passwords`, made on the first start only. Thresholds (a result
slower than this is a failure) and their notifications are set in the UI,
under Settings; Uptime Kuma only knows whether the app answers.
