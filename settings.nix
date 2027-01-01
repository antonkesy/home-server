# every site-specific value; modules take it as `settings`. what is personal
# (names, addresses, ids) is not in the repo but in `private`, which is
# /var/lib/home-server/private.nix on lab; private.example/private.nix is its
# template
{ private }:

let
  storageRoot = "/mnt/storage";
in
{
  hostName = "lab";

  # primary account; owns the storage tree
  user = "ak";
  group = "lab";
  # the login for the services that want an email (immich, bookorbit)
  inherit (private) adminEmail;

  inherit (private) git;

  timeZone = "Europe/Berlin";
  locale = "en_US.UTF-8";
  phoneRegion = "DE";
  ocrLanguages = "deu+eng";

  lan = {
    # address reservation on the TP-Link BE550, held by the wi-fi card's MAC
    inherit (private.lan) address subnet router;
    # the router hands out no domain; home.arpa is the one reserved for home
    # networks (RFC 8375), so it never shadows a public name
    domain = "home.arpa";
  };

  # modules/wifi.nix: lab's link to the LAN. the passphrase is not here but
  # in /var/lib/wifi/secrets, from `just wifi-psk`
  wifi = {
    ssid = private.wifiSsid;
    # regulatory domain, ISO 3166 code
    country = "DE";
  };

  # modules/proxy.nix: every web ui at https://<subdomain>.<domain>, one
  # wildcard certificate from let's encrypt over hostinger's dns api. the names
  # only resolve on the LAN, through pi-hole; the domain's public records are
  # left alone
  inherit (private) domain;
  # keyed like `ports`; nextcloud and gamja (the irc web client,
  # modules/soju.nix) are served by nginx itself, and overview is the start
  # page linking all the others (modules/overview.nix)
  subdomains = {
    overview = "lab";
    homeAssistant = "home";
    jellyfin = "jellyfin";
    audiobookshelf = "audiobooks";
    nextcloud = "cloud";
    paperless = "paperless";
    immich = "photos";
    musicGrabber = "music";
    metube = "youtube";
    bookOrbit = "books";
    pihole = "pihole";
    gamja = "chat";
    yass = "scan";
    forgejo = "git";
    uptimeKuma = "uptime";
    speedtestTracker = "speed";
    microbin = "paste";
    convertx = "convert";
  };

  # pi-hole upstreams; also the host's own resolvers (modules/pihole.nix)
  upstreamDns = [
    "1.1.1.1"
    "1.0.0.1"
  ];

  # mdadm RAID1 mirror over the two 4 TB disks, ext4 labelled `storage`
  storage = {
    root = storageRoot;
    # the array is found by filesystem label, not by uuid
    label = "storage";
    # hdparm's 30-minute units: 241 = 30 min. multiples of 30, up to 330
    standbyMinutes = 30;
    # created by modules/storage.nix as user:group, setgid and group-writable;
    # each one is also a nextcloud external storage
    dirs = [
      "Movies"
      "Music"
      "Shows"
      "Audiobooks"
      "Podcasts"
      "YouTube"
      "Soundtracks"
      "Books"
      "Photos"
      "Documents"
      "Archive"
      "Backups"
      "Games"
    ];
    # first saturday; a read-check of 3.6 T runs for hours at low priority
    scrubOnCalendar = "Sat *-*-1..7 03:00";
  };

  # Documents/Paperless in Nextcloud
  paperless = {
    dir = "${storageRoot}/Documents/Paperless";
  };

  # modules/immich.nix
  immich = {
    # the read-only external library; one of storage.dirs
    libraryDir = "Photos";
    # uploads from the app; under the library dir so nextcloud sees them, and
    # excluded from the external library so immich does not import them twice
    uploadDir = "${storageRoot}/Photos/Immich";
    # daily external-library scan, in the same disk-wake window as
    # nextcloud.previewOnCalendar
    scanCron = "0 8 * * *";
    # thumbnails, memories, face clustering; upstream runs them at midnight
    nightlyAt = "08:00";
  };

  # modules/jellyfin.nix
  jellyfin = {
    # the full library scan, daily instead of upstream's every 12 h counted
    # from startup. after ytdl-sub's 08:00 run, in the same disk-wake window
    libraryScanAt = "08:15";
  };

  # modules/nextcloud.nix
  nextcloud = {
    # the storage.dirs whose previews are built ahead of time. pre-generating
    # the whole array once filled the SSD
    previewDirs = [ "Photos" ];
    # a preview run is skipped while / has less free than this, in GB
    previewMinFreeGB = 50;
    # daily pass over previewDirs
    previewOnCalendar = "08:00";
  };

  # modules/musicgrabber.nix: single-track downloads from the web UI
  musicGrabber = {
    # one of storage.dirs; downloads land in <Artist>/<Album>/ underneath,
    # where jellyfin and nextcloud already look
    dir = "${storageRoot}/Music";
    # pinned; bump by hand. fully qualified: podman has no search registries
    image = "docker.io/g33kphr33k/musicgrabber:4.7.3";
  };

  # modules/metube.nix: one video, playlist or channel at a time, pasted into
  # the web UI. no login, so LAN and tailnet only
  metube = {
    # inside YouTube, so jellyfin's library and nextcloud see the files; a
    # playlist or channel gets a folder of its own underneath
    dir = "${storageRoot}/YouTube/Downloads";
    # pinned; bump by hand. upstream tags every yt-dlp release by date
    image = "ghcr.io/alexta69/metube:2026.12.17";
  };

  # modules/speedtest-tracker.nix: lab's internet speed over time, an ookla
  # speed test on a schedule. lab is on wi-fi, so what it measures is the
  # line and lab's wi-fi together; a test fills both for about half a minute
  speedtestTracker = {
    # cron, in utc
    schedule = "6 */2 * * *";
    # pinned; bump by hand. linuxserver's build of upstream's release
    image = "lscr.io/linuxserver/speedtest-tracker:v1.15.3-ls189";
  };

  # modules/bookorbit.nix: the ebook library, read in place
  bookOrbit = {
    # one of storage.dirs; mounted as /books, scanned where it is. uploads
    # from the web UI land in it as ak:lab
    dir = "${storageRoot}/Books";
    # pinned; bump by hand
    image = "ghcr.io/bookorbit/bookorbit:3.13.0";
  };

  # modules/audiobookshelf.nix: audiobooks and podcasts, read in place
  audiobookshelf = {
    # both in storage.dirs; added as libraries by hand in the web UI
    audiobooksDir = "${storageRoot}/Audiobooks";
    podcastsDir = "${storageRoot}/Podcasts";
  };

  # modules/ytdl-sub.nix: youtube channels as jellyfin tv shows
  ytdlSub = {
    # one of storage.dirs; each show is <name>/Season NN/ underneath
    dir = "${storageRoot}/YouTube";
    # a ytdl-sub media quality preset; best is whatever youtube has, 4K
    # included, merged into mp4
    quality = "Best Video Quality";
    # sponsorblock segments marked as chapters in every video, for jellyfin to
    # skip; the video itself stays whole. every category ytdl-sub knows. the
    # chapters are titled "[SponsorBlock]: <name>" (README, ytdl-sub)
    sponsorBlock = [
      "sponsor" # Sponsor
      "selfpromo" # Unpaid/Self Promotion
      "interaction" # Interaction Reminder
      "intro" # Intermission/Intro Animation
      "outro" # Endcards/Credits
      "preview" # Preview/Recap
      "filler" # Filler Tangent
      "music_offtopic" # Non-Music Section
      "poi_highlight" # Highlight, a single point
    ];
    # a video is fetched only once it is this many days old, so the
    # crowd-sourced sponsorblock segments have had time to arrive. 0 is the
    # morning after the upload
    delayDays = 3;
    # ytdl-sub stops a show at a video below 361p, taken for youtube
    # throttling. a video that really is that small stops its show on every
    # run, and nothing after it comes; uploads from before 2008 are let
    # through (modules/ytdl-sub.nix), and a title containing one of these
    lowResolutionTitles = [ ];
    # daily, in the window nextcloud.previewOnCalendar already wakes the
    # disks for
    onCalendar = "08:00";
    # the shows live in <dir>/subscriptions.yaml, edited in nextcloud and read
    # on every run. this only seeds that file when it does not exist yet.
    # show name -> seasons, as ytdl-sub's TV Show Collection takes them.
    # s01 is usually the channel itself, which catches every upload no
    # playlist below claims; s02 and up are playlists; s00 is specials.
    # the whole history is downloaded on the first run. a /show/VL<id> link
    # from youtube is the playlist <id>
    initialShows = {
      "coldmirror" = {
        s01_name = "Videos";
        s01_url = "https://www.youtube.com/@coldmirror";
        s02_name = "5 Minuten Harry Podcast";
        s02_url = "https://www.youtube.com/playlist?list=PLDvBqWb1UAGeEt9n6vFH_zdGw65Obf3sH";
      };
    };
  };

  # modules/yass.nix: scanning from the browser, on the epson DS-530 II.
  # no login, so LAN and tailnet only. a finished scan is downloaded, or
  # saved straight into paperless's consume folder
  yass = {
    # a substring of the sane device id, epsonds:libusb:<bus>:<device>; the
    # number changes on every replug
    device = "epsonds";
    # the DS-530 II feeds sheets only and reads both sides in one pass; blank
    # backs are dropped by the blank page detection. each browser can still
    # pick another source, and remembers it
    source = "duplex";
  };

  # modules/microbin.nix: text and small files, passed between machines. no
  # login, so LAN and tailnet only
  microbin = {
    # what a paste gets when it does not say; 10min, 1hour, 24hour, 1week,
    # 1month, ..., never
    defaultExpiry = "never";
    # per file. they are on the SSD and in every weekly archive; anything
    # bigger belongs in nextcloud
    maxFileMB = 100;
  };

  # modules/convertx.nix: images, video, audio, documents and ebooks from one
  # format into another. no login, so LAN and tailnet only
  convertx = {
    # uploads and results are deleted once they are older than this; looked
    # at just as often, so at the latest after twice as long
    keepHours = 24;
    # files of one upload converted at the same time
    parallel = 2;
    # upload, conversion and the page together; an upload is in memory whole
    # until it has arrived
    memoryMax = "6G";
  };

  # modules/forgejo.nix: the git forge, with actions. the login is `user`,
  # the password /var/lib/forgejo/admin-pass
  forgejo = {
    # repositories and lfs objects, on the array for the mirror. not one of
    # storage.dirs: no share, forgejo alone reads it. the rest of its state
    # stays on the SSD
    dir = "${storageRoot}/Forgejo";
    # the repository health check and the mirror updates, which read every
    # repository; in the window the disks are awake for anyway
    repoJobsAt = "08:00";
    # modules/forgejo.nix: actions jobs in podman containers on lab
    runner = {
      # jobs at once; lab is four cores, and serves everything else too
      capacity = 1;
      # <label a workflow's runs-on names>:docker://<image>. ubuntu-latest is
      # the image act runs github's workflows in; the others are plain node,
      # what most actions need
      labels = [
        "ubuntu-latest:docker://ghcr.io/catthehacker/ubuntu:act-24.04"
        "debian-latest:docker://node:22-bookworm"
        "docker:docker://node:22-bookworm"
      ];
    };
  };

  # modules/soju.nix: the irc bouncer, ircs://<subdomain>.<domain>:<ports.soju>.
  # the login is `user`, the password /var/lib/soju/admin-pass
  soju = {
    subdomain = "irc";
    # created when missing; afterwards BouncerServ owns them. the nickserv
    # login comes from `just libera-pw`, which `just install` asks until soju
    # has one
    networks = [
      {
        name = "libera";
        addr = "ircs://irc.libera.chat:6697";
        nick = private.ircNick;
        # joined by soju, so every client, gamja included, is in them
        channels = [
          "#handbrake"
          "#handbrake-dev"
        ];
      }
    ];
  };

  # modules/thread.nix: the thread border router, on the sonoff dongle plus
  # mg24 (usb). it has to run the openthread rcp firmware; `just thread-radio`
  # says which firmware it has, and at which baud rate
  thread = {
    # by serial number: the zigbee dongle has the same usb id
    radio = private.threadRadio;
    # what the firmware was built for, as its file name says: sonoff's
    # openthread rcp 2.7.2.0 (nerivec's silabs-firmware-builder), at
    # 460800 with software flow control, so no rts/cts
    baudRate = 460800;
    flowControl = false;
    # lab's link to the LAN (modules/wifi.nix), where the mesh's routes are
    # advertised
    backbone = "wlo1";
  };

  # `just check-usb`: what is plugged in where. port is the device's name under
  # /sys/bus/usb/devices, <bus>-<port>[.<hub port>...]; speed is in Mb/s as
  # that directory's `speed` holds it (480 is USB 2, 5000 and up USB 3).
  # driver = false for a device only userspace talks to; otherwise a kernel
  # driver has to have claimed it. a device not listed here is printed by the
  # check, with all three
  usb = [
    # the array's enclosure: a hub on 2-2 with one bridge per disk behind it
    {
      name = "storage bridge 1";
      id = "174c:235c";
      port = "2-2.1";
      speed = 10000;
    }
    {
      name = "storage bridge 2";
      id = "174c:235c";
      port = "2-2.2";
      speed = 10000;
    }
    {
      name = "zigbee dongle";
      id = "10c4:ea60";
      port = "3-1";
      speed = 12;
    }
    # thread, for the border router (thread.radio)
    {
      name = "thread dongle";
      id = "10c4:ea60";
      port = "3-2";
      speed = 12;
    }
    {
      name = "bluetooth dongle";
      id = "2357:0604";
      port = "3-7";
      speed = 12;
    }
    # the mainboard's own, on an internal header
    {
      name = "onboard bluetooth";
      id = "8087:0033";
      port = "3-10";
      speed = 12;
    }
    # the scanner (modules/yass.nix). sane opens it through libusb while it
    # scans, so no kernel driver ever binds it
    {
      name = "scanner";
      id = "04b8:0182";
      port = "4-3";
      speed = 5000;
      driver = false;
    }
  ];

  # `just backup`, `just restore`
  backup = {
    # lab's own archives, under the user-facing Backups
    dir = "${storageRoot}/Backups/lab";
    keep = 8;
    # after pi-hole's sunday 03:xx gravity run and the nix jobs
    onCalendar = "Sun 05:30";
  };

  # modules/offsite.nix: the array onto external disks that leave the flat,
  # in turn, as borg repos. each is ext4 labelled with its name; `just
  # offsite <disk>` sets one up and backs up onto it
  offsite = {
    disks = [
      "offsite-a"
      "offsite-b"
    ];
    # one disk a month: each disk's uptime kuma monitor turns red when the
    # disk has not been backed up for this times the number of disks
    everyDays = 30;
    # borg prune: what each disk keeps besides its newest backup
    keep.monthly = 6;
  };

  # the devices' ids (modules/home-assistant-entities.nix)
  inherit (private) homeAssistant;

  # pi-hole domain lists, applied on every boot (modules/pihole.nix);
  # an entry removed here stays until deleted in the web UI
  pihole.domains = [
    {
      type = "allow";
      kind = "regex";
      domain = "(\\.|^)video-stats\\.l\\.google\\.com$";
      comment = "ReVanced YT History";
    }
    {
      type = "allow";
      kind = "regex";
      domain = "(\\.|^)s\\.youtube\\.com$";
      comment = "ReVanced YT History";
    }
    {
      type = "deny";
      kind = "regex";
      domain = "(\\.|^)instagram\\.com$";
      comment = "";
    }
  ];

  # all opened in the firewall; the web ones are also behind the proxy
  ports = {
    ssh = 22;
    dns = 53;
    http = 80;
    https = 443;
    pihole = 4000;
    # plain http fallback; the vhost itself is cloud.<domain>
    nextcloud = 8080;
    # jellyfin reads its port from its own network.xml; 8096 is that default
    jellyfin = 8096;
    homeAssistant = 8123;
    paperless = 28981;
    immich = 2283;
    musicGrabber = 38274;
    # upstream's 8081 is otbr-agent's rest api on the host
    metube = 8086;
    bookOrbit = 3000;
    audiobookshelf = 13378;
    # ircs, not behind the proxy (modules/soju.nix)
    soju = 6697;
    yass = 8085;
    microbin = 8087;
    convertx = 8089;
    # upstream's 3000 is bookorbit's
    forgejo = 3030;
    uptimeKuma = 3001;
    speedtestTracker = 8765;
  };
}
