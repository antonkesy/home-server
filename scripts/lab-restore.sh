# shellcheck shell=bash
# put a lab-backup archive onto a freshly installed machine
set -euo pipefail

src="${1:-}"
src="${src:-${LAB_BACKUP_DIR:?}}"
host="${LAB_HOST:?}"

if [ -d "$src" ]; then
  archive=$(find "$src" -maxdepth 1 -name "$host-*.tar.zst" | sort | tail -n 1 || true)
else
  archive="$src"
fi
[ -n "$archive" ] && [ -f "$archive" ] || { echo "no archive at $src" >&2; exit 1; }

# lab-backup's lock; its timer is Persistent and may fire on a fresh boot
exec 9>/run/lock/lab-backup.lock
flock -n 9 || { echo "a backup is running" >&2; exit 1; }
systemctl stop lab-backup.timer

stage=$(mktemp -d /var/tmp/lab-restore.XXXXXX)
trap 'rm -rf "$stage"; systemctl start lab-backup.timer' EXIT

echo "restoring $archive"
# both sit at the front of the archive
tar --zstd -xOf "$archive" --occurrence=1 manifest
echo
tar --zstd -xf "$archive" -C "$stage" --occurrence=1 nextcloud.pgdump
# archives from before immich have no dump; the fresh install's db then stays
tar --zstd -xf "$archive" -C "$stage" --occurrence=1 immich.pgdump 2>/dev/null || true
tar --zstd -xf "$archive" -C "$stage" --occurrence=1 bookorbit.pgdump 2>/dev/null || true
tar --zstd -xf "$archive" -C "$stage" --occurrence=1 forgejo.pgdump 2>/dev/null || true
tar --zstd -xf "$archive" -C "$stage" --occurrence=1 zigbee.db 2>/dev/null || true
tar --zstd -xf "$archive" -C "$stage" --occurrence=1 uptime-kuma.db 2>/dev/null || true

systemctl stop home-assistant.service matter-server.service otbr-agent.service jellyfin.service audiobookshelf.service \
  paperless-scheduler.service paperless-task-queue.service podman-pihole.service \
  podman-musicgrabber.service podman-metube.service podman-bookorbit.service podman-speedtest-tracker.service microbin.service soju.service nginx.service phpfpm-nextcloud.service nextcloud-cron.timer nextcloud-media-watch.service \
  immich-server.service immich-machine-learning.service tailscaled.service \
  forgejo.service "forgejo-runner-$host.service" uptime-kuma.service

# fresh-install WALs would replay over the restored db
rm -f /var/lib/paperless/db.sqlite3-{wal,shm,journal} \
  /var/lib/pihole/gravity.db-{wal,shm,journal} \
  /var/lib/jellyfin/data/*.db-{wal,shm,journal} \
  /var/lib/audiobookshelf/config/*.sqlite-{wal,shm,journal} \
  /var/lib/hass/zigbee.db-{wal,shm,journal} \
  /var/lib/private/uptime-kuma/kuma.db-{wal,shm,journal}

# var/lib/home-server stays as it is: the system was built from it, with this
# machine's hardware-configuration.nix (`just private-restore` takes it out)
# anchored: zigbee.db is the top-level snapshot, not a file under /var/lib/hass
tar --zstd -xf "$archive" -C / --anchored --exclude=manifest --exclude='*.pgdump' --exclude=zigbee.db --exclude=uptime-kuma.db --exclude=var/lib/home-server
[ ! -f "$stage/zigbee.db" ] || cp "$stage/zigbee.db" /var/lib/hass/zigbee.db
# a DynamicUser's uid is whatever the state directory is owned by
if [ -f "$stage/uptime-kuma.db" ]; then
  install -m 0640 "$stage/uptime-kuma.db" /var/lib/private/uptime-kuma/kuma.db
  chown --reference=/var/lib/private/uptime-kuma /var/lib/private/uptime-kuma/kuma.db
fi

# uids differ between installs
chown -R nextcloud:nextcloud /var/lib/nextcloud/config /var/lib/nextcloud/data
[ -d /var/lib/nextcloud/store-apps ] && chown -R nextcloud:nextcloud /var/lib/nextcloud/store-apps
chown -R hass:hass /var/lib/hass
chown -R jellyfin:jellyfin /var/lib/jellyfin
[ -d /var/lib/audiobookshelf ] && chown -R audiobookshelf:audiobookshelf /var/lib/audiobookshelf
chown -R paperless:paperless /var/lib/paperless
[ -d /var/lib/immich ] && chown -R immich:immich /var/lib/immich
chown -R 1000:1000 /var/lib/pihole
[ -d /var/lib/musicgrabber ] && chown -R 1000:1000 /var/lib/musicgrabber
[ -d /var/lib/metube ] && chown -R 1000:1000 /var/lib/metube
[ -d /var/lib/bookorbit/data ] && chown -R 1000:1000 /var/lib/bookorbit/data
[ -d /var/lib/soju ] && chown -R soju:soju /var/lib/soju
[ -d /var/lib/forgejo ] && chown -R forgejo:forgejo /var/lib/forgejo
# the runner's uuid and token are root's, read through LoadCredential
if [ -d /var/lib/forgejo/runner ]; then
  chown -R root:root /var/lib/forgejo/runner
  chmod 0700 /var/lib/forgejo/runner
  chmod 0600 /var/lib/forgejo/runner/*
fi

secrets=()
for f in /var/lib/nextcloud/admin-pass /var/lib/paperless/admin-pass /var/lib/immich/admin-pass \
  /var/lib/pihole/pihole.env /var/lib/soju/admin-pass /var/lib/forgejo/admin-pass \
  /var/lib/bookorbit/admin-pass /var/lib/bookorbit/bookorbit.env /var/lib/acme/hostinger.env; do
  [ -e "$f" ] && secrets+=("$f")
done
chown root:root "${secrets[@]}" /etc/ssh/ssh_host_*_key*
chmod 0600 "${secrets[@]}" /etc/ssh/ssh_host_*_key
chmod 0644 /etc/ssh/ssh_host_*_key.pub
# read by the unprivileged daemon (modules/wifi.nix)
if [ -e /var/lib/wifi/secrets ]; then
  chown root:wpa_supplicant /var/lib/wifi/secrets
  chmod 0640 /var/lib/wifi/secrets
fi

pg() { runuser -u postgres -- "$@"; }
pg dropdb -h /run/postgresql --force --if-exists nextcloud
pg createdb -h /run/postgresql -O nextcloud nextcloud
pg pg_restore -h /run/postgresql -d nextcloud --no-owner --role=nextcloud -1 --exit-on-error "$stage/nextcloud.pgdump"

if [ -f "$stage/immich.pgdump" ]; then
  pg dropdb -h /run/postgresql --force --if-exists immich
  pg createdb -h /run/postgresql -O immich immich
  # the extensions (vchord, vector, ...) are created by postgresql-setup on a fresh db
  systemctl restart postgresql-setup.service
  pg pg_restore -h /run/postgresql -d immich --no-owner --role=immich -1 --exit-on-error "$stage/immich.pgdump"
fi

if [ -f "$stage/bookorbit.pgdump" ]; then
  pg dropdb -h /run/postgresql --force --if-exists bookorbit
  pg createdb -h /run/postgresql -O bookorbit bookorbit
  # the extensions, as superuser
  systemctl restart postgresql-setup.service
  pg pg_restore -h /run/postgresql -d bookorbit --no-owner --role=bookorbit -1 --exit-on-error "$stage/bookorbit.pgdump"
fi

if [ -f "$stage/forgejo.pgdump" ]; then
  pg dropdb -h /run/postgresql --force --if-exists forgejo
  pg createdb -h /run/postgresql -O forgejo forgejo
  pg pg_restore -h /run/postgresql -d forgejo --no-owner --role=forgejo -1 --exit-on-error "$stage/forgejo.pgdump"
fi

# host keys changed
systemctl restart sshd.service

# config.php exists, so this upgrades instead of installing
systemctl start nextcloud-setup.service
nextcloud-occ maintenance:data-fingerprint
# user files are not in the backup; drop their cache rows. the array is scanned in the background
nextcloud-occ files:scan --all --home-only

systemctl start nextcloud-cron.timer \
  nextcloud-external-storage.service nextcloud-media-watch.service \
  otbr-agent.service matter-server.service home-assistant.service podman-pihole.service podman-musicgrabber.service podman-metube.service podman-bookorbit.service podman-speedtest-tracker.service microbin.service soju.service \
  jellyfin.service audiobookshelf.service paperless-scheduler.service nginx.service phpfpm-nextcloud.service
systemctl start --no-block nextcloud-media-scan.service
systemctl start immich-server.service immich-machine-learning.service tailscaled.service forgejo.service uptime-kuma.service
systemctl start --no-block immich-setup.service bookorbit-setup.service soju-setup.service \
  forgejo-setup.service "forgejo-runner-$host.service" uptime-kuma-setup.service
# the passphrase is read on connect; a running daemon may have given up on it
systemctl try-restart --no-block wpa_supplicant.service
# skipped at boot while the token was missing
systemctl start --no-block 'acme-order-renew-*.service'

echo "restored; check with: just status && just passwords"
