# YouTube

## ytdl-sub

ytdl-sub (`modules/ytdl-sub.nix`) archives YouTube channels into
`/mnt/storage/YouTube` as Jellyfin TV shows; adding one is [below](#following-channels). There is no web UI and no port. `ytdl-sub-youtube.timer` runs the
nixpkgs module's oneshot daily at 08:00, and before each run
`ytdl-sub-youtube-prepare` wraps `YouTube/subscriptions.yaml` - only the
shows, so it stays editable in Nextcloud without a rebuild - into the
_Jellyfin TV Show Collection_ preset, the quality (`ytdlSub.quality`:
the best youtube has, 4K included, merged into mp4 - a 4K channel is tens
of GB), the SponsorBlock chapters and the target directory, all of which
stay in Nix. A missing file is seeded from `ytdlSub.initialShows`; a broken one
fails the run with yq's parse error in `just logs ytdl-sub-youtube`.
Videos are
staged on the SSD in `/var/lib/ytdl-sub/youtube/working` rather than
upstream's `/run`, which is RAM. The unit runs in `lab` with `UMask=0002`
and without upstream's `PrivateUsers`, which would leave `lab` unmapped. It
waits on the array, because the per-show download archives live there and
a run without them would start every show over on the SSD. In Jellyfin, add
`/mnt/storage/YouTube` by hand as a _Shows_ library with the NFO metadata
reader on and the online metadata fetchers off; ytdl-sub writes the NFOs
and posters. yt-dlp comes from nixpkgs, so when YouTube breaks it, the fix
is `just upgrade`.

SponsorBlock segments are marked, never cut: every category in
`ytdlSub.sponsorBlock` is embedded as a chapter, and Jellyfin skips them
([below](#skipping-sponsors-in-jellyfin)). SponsorBlock is crowd-sourced
and a video is fetched exactly once, so ytdl-sub waits until a video is
`ytdlSub.delayDays` (3) old; a newer one is left for a later run. The
`[SponsorBlock]` chapter titles are yt-dlp's.

## MeTube

MeTube (`modules/metube.nix`) is the one-off path into YouTube: paste
a video, playlist or channel link at `https://youtube.home.example` and it
lands in `/mnt/storage/YouTube/Downloads` (`metube.dir`), a playlist or
channel in a folder of its own. It is a podman container on host port
8086, since its own 8081 is otbr-agent's REST API on lab. Files are
`ak:lab` with umask 002 (`PUID`, `UMASK`; the group id is read with
`getent` at start like MusicGrabber), and `CHOWN_DIRS` is off so a start
never walks the share. Queue, history, its own subscriptions and an
uploaded cookies file live on the SSD in `/var/lib/metube/state`; a video
is staged in `/var/lib/metube/temp` before it moves onto the array. It
shares nothing with ytdl-sub: when YouTube asks it to sign in, upload a
cookies.txt in its UI. Jellyfin's YouTube library shows `Downloads` as one
more show. yt-dlp is the one in the image, so a YouTube breakage is fixed
by bumping `metube.image`. No login: LAN and tailnet only.

## Following channels

`/mnt/storage/YouTube/subscriptions.yaml` is the list of followed channels;
edit it through Nextcloud (`YouTube` share) or on the server, no rebuild.
`just youtube-list` prints it, `just youtube` downloads now instead of at
08:00. One entry per show, one season per URL:

```yaml
coldmirror:
  s01_name: Videos # the channel: every upload no later season claims
  s01_url: https://www.youtube.com/@coldmirror
  s02_name: 5 Minuten Harry Podcast # a playlist
  s02_url: https://www.youtube.com/playlist?list=PLDvBqWb1UAGeEt9n6vFH_zdGw65Obf3sH
```

- The show name is the folder and the Jellyfin title. Episodes are numbered
  by upload date - `s02.e22021101` is season 2, 2022-02-11, the first that
  day - which keeps the order stable as uploads arrive; the title Jellyfin
  shows is the video's own.
- Up to 40 seasons, `s00` is Specials, and a season can take a list of
  URLs (several channels, or single `watch?v=` videos).
- A video in several URLs is downloaded once, into the highest season - so
  put playlists after the channel.
- Playlist URLs: open the playlist and copy its `list=` id; a
  `youtube.com/show/VL<id>` link is the playlist `<id>`.
- A new show downloads its whole history on its first run. Removing an entry
  stops downloads but keeps the files.

YouTube refuses most downloads from a home IP without a signed-in session
("Sign in to confirm you're not a bot" in `just logs ytdl-sub-youtube`; the
show still reports success, with 0 files). Use a throwaway Google account,
not your own - YouTube can block an account it sees downloading. In a private
browser window, sign in, open youtube.com, export its cookies as
`cookies.txt` (Netscape format, e.g. the _Get cookies.txt LOCALLY_
extension), then close the window without signing out, so the session is not
rotated away. Copy the file to lab, `just youtube-cookies cookies.txt`,
delete the copy. It is not in the backup; when the bot errors come back, the
session has expired, so export it again.

A show that stops with "downloaded at a low resolution … you've probably
been throttled" either hit throttling, which passes after a few hours, or a
video that really is below 361p. The same title on every run means the
latter: add it to `ytdlSub.lowResolutionTitles`. Uploads from before 2008,
when YouTube had nothing larger, are let through on their own; the check stays
on for everything else.

## Skipping sponsors in Jellyfin

ytdl-sub writes each SponsorBlock segment into the video as a chapter titled
`[SponsorBlock]: <category>`; where segments overlap, one chapter carries
both, e.g. `[SponsorBlock]: Preview/Recap, Unpaid/Self Promotion`. Jellyfin
turns chapters into _media segments_ (Intro, Outro, Preview, Commercial)
with the **Chapter Segments Provider** plugin, and a client skips a segment
type it is told to. None of this is in Nix - Jellyfin keeps it in its data
dir - so, once:

1. Dashboard > Plugins > Catalog: install _Chapter Segments Provider_,
   restart Jellyfin.
2. Its settings, one regex per segment type. Not anchored at the end, so a
   combined chapter matches too:

   | Segment    | Regex                                                                         | Categories                      |
   | ---------- | ----------------------------------------------------------------------------- | ------------------------------- |
   | Commercial | `^\[SponsorBlock\]: .*(Sponsor\|Unpaid/Self Promotion\|Interaction Reminder)` | sponsor, selfpromo, interaction |
   | Intro      | `^\[SponsorBlock\]: .*Intermission/Intro Animation`                           | intro                           |
   | Outro      | `^\[SponsorBlock\]: .*Endcards/Credits`                                       | outro                           |
   | Preview    | `^\[SponsorBlock\]: .*Preview/Recap`                                          | preview                         |

   A combined chapter can match two rows; with both set to _Skip_ it is
   skipped either way. Filler Tangent, Non-Music Section and Highlight have
   no segment type;
   they stay ordinary chapters to jump to or past. The `^\[SponsorBlock\]`
   prefix keeps a channel's own chapter called "Intro" out of it.

3. Dashboard > Scheduled Tasks: run the media segment task (or a library
   scan) once; new videos get theirs on every scan after.
4. In every client's playback settings, under media segments: set
   Commercial (and Intro, Outro, Preview, as wanted) to _Skip_, or _Ask to
   skip_ for a button instead. Per user and per client: the web UI, the
   Android app and Jellyfin Media Player each need it once.

A video downloaded before a segment was submitted keeps no chapter for it;
`ytdlSub.delayDays` is what makes that rare.
