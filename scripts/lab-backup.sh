# shellcheck shell=bash
# config + secrets snapshot; user files, media and caches stay out
set -euo pipefail

dest="${1:-}"
dest="${dest:-${LAB_BACKUP_DIR:?}}"
host="${LAB_HOST:?}"
: "${LAB_YOUTUBE_SUBSCRIPTIONS:?}"
keep="${LAB_BACKUP_KEEP:?}"
[ "$keep" -ge 1 ] || { echo "keep must be >= 1" >&2; exit 1; }

exec 9>/run/lock/lab-backup.lock
flock -n 9 || { echo "another backup is running" >&2; exit 1; }

mkdir -p "$dest" || { echo "$dest unreachable" >&2; exit 1; }

# room for the staged archive (KiB)
[ "$(df --output=avail -k /var/tmp | tail -n 1)" -ge 2097152 ] || { echo "/var/tmp is full" >&2; exit 1; }

stage=$(mktemp -d /var/tmp/lab-backup.XXXXXX)
name="$host-$(date +%Y-%m-%d-%H%M).tar.zst"
# sqlite holders, matter-server's live json and otbr-agent's network, down
# only for the copy
stopped=(matter-server.service otbr-agent.service jellyfin.service audiobookshelf.service paperless-scheduler.service paperless-task-queue.service podman-pihole.service podman-musicgrabber.service podman-metube.service podman-bookorbit.service podman-speedtest-tracker.service microbin.service soju.service)
restarted=("${stopped[@]}")
down=0
cleanup() {
  [ "$down" = 0 ] || systemctl start "${restarted[@]}" || true
  rm -rf "$stage"
  rm -f "$dest/$name.part"
}
trap cleanup EXIT

# -Z0: tar compresses it
runuser -u postgres -- pg_dump -h /run/postgresql -Fc -Z0 --no-sync nextcloud > "$stage/nextcloud.pgdump"
runuser -u postgres -- pg_dump -h /run/postgresql -Fc -Z0 --no-sync immich > "$stage/immich.pgdump"
runuser -u postgres -- pg_dump -h /run/postgresql -Fc -Z0 --no-sync bookorbit > "$stage/bookorbit.pgdump"
runuser -u postgres -- pg_dump -h /run/postgresql -Fc -Z0 --no-sync forgejo > "$stage/forgejo.pgdump"
# zha's network key and pairings; home assistant stays up, so sqlite's online
# backup rather than the live file and its wal
staged=(manifest nextcloud.pgdump immich.pgdump bookorbit.pgdump forgejo.pgdump)
if [ -e /var/lib/hass/zigbee.db ]; then
  sqlite3 /var/lib/hass/zigbee.db ".backup '$stage/zigbee.db'"
  staged+=(zigbee.db)
fi
# uptime kuma's monitors, notifications and settings, from a live copy like
# zigbee.db; the history is dropped from it, the heartbeats alone run to
# hundreds of MB
kuma=/var/lib/private/uptime-kuma/kuma.db
if [ -e "$kuma" ]; then
  sqlite3 "$kuma" ".backup '$stage/uptime-kuma.db'"
  sqlite3 "$stage/uptime-kuma.db" \
    'DELETE FROM heartbeat; DELETE FROM stat_minutely; DELETE FROM stat_hourly; DELETE FROM stat_daily; VACUUM;'
  staged+=(uptime-kuma.db)
fi

printf 'host=%s\ndate=%s\nnixos=%s\nstateVersion=%s\nnextcloud=%s\nimmich=%s\npostgresql=%s\n' \
  "$host" "$(date -Is)" "$(cat /run/current-system/nixos-version)" \
  "${LAB_STATE_VERSION:?}" "${LAB_NEXTCLOUD_VERSION:?}" "${LAB_IMMICH_VERSION:?}" "${LAB_PG_VERSION:?}" > "$stage/manifest"

down=1
systemctl stop "${stopped[@]}"

cd /
shopt -s nullglob
include=()
for p in var/lib/home-server etc/ssh/ssh_host_*_key etc/ssh/ssh_host_*_key.pub \
  var/lib/nextcloud/admin-pass var/lib/nextcloud/config var/lib/nextcloud/store-apps \
  var/lib/nextcloud/data/.ocdata var/lib/nextcloud/data/appdata_* \
  var/lib/paperless/admin-pass var/lib/paperless/db.sqlite3* \
  var/lib/paperless/nixos-paperless-secret-key.env \
  var/lib/paperless/superuser-state var/lib/paperless/src-version \
  var/lib/immich/admin-pass var/lib/immich/profile \
  var/lib/bookorbit/admin-pass var/lib/bookorbit/bookorbit.env var/lib/bookorbit/data \
  var/lib/acme/hostinger.env var/lib/wifi/secrets \
  var/lib/hass var/lib/jellyfin var/lib/audiobookshelf var/lib/pihole var/lib/musicgrabber var/lib/metube/state var/lib/tailscale var/lib/soju \
  var/lib/private/matter-server var/lib/private/microbin var/lib/thread \
  var/lib/forgejo var/lib/private/uptime-kuma/admin-pass var/lib/speedtest-tracker \
  var/lib/offsite/passphrase \
  "${LAB_YOUTUBE_SUBSCRIPTIONS#/}"; do
  [ -e "$p" ] && include+=("$p")
done

rc=0
# manifest and dumps first, so a restore reads them without streaming the rest
tar --use-compress-program='zstd -T0' -cf "$stage/$name" --anchored --wildcards \
  --exclude='var/lib/nextcloud/config/override.config.php' \
  --exclude='var/lib/nextcloud/data/appdata_*/preview' \
  --exclude='var/lib/hass/home-assistant_v2.db*' \
  --exclude='var/lib/hass/zigbee.db*' \
  --exclude='var/lib/hass/home-assistant.log*' \
  --exclude='var/lib/hass/deps' \
  --exclude='var/lib/hass/tts' \
  --exclude='var/lib/hass/backups' \
  --exclude='var/lib/hass/.cache' \
  --exclude='var/lib/hass/configuration.yaml' \
  --exclude='var/lib/jellyfin/metadata' \
  --exclude='var/lib/jellyfin/log' \
  --exclude='var/lib/jellyfin/transcodes' \
  --exclude='var/lib/jellyfin/data/keyframes' \
  --exclude='var/lib/jellyfin/data/subtitles' \
  --exclude='var/lib/jellyfin/data/attachments' \
  --exclude='var/lib/audiobookshelf/metadata/cache' \
  --exclude='var/lib/audiobookshelf/metadata/logs' \
  --exclude='var/lib/audiobookshelf/metadata/streams' \
  --exclude='var/lib/audiobookshelf/metadata/backups' \
  --exclude='var/lib/pihole/pihole-FTL.db*' \
  --exclude='var/lib/pihole/macvendor.db' \
  --exclude='var/lib/pihole/gravity_old.db' \
  --exclude='var/lib/pihole/listsCache' \
  --exclude='var/lib/bookorbit/data/book-bucket' \
  --exclude='var/lib/speedtest-tracker/config/log' \
  --exclude='var/lib/forgejo/custom/conf/app.ini' \
  --exclude='var/lib/forgejo/conf/locale' \
  --exclude='var/lib/forgejo/log' \
  --exclude='var/lib/forgejo/data/tmp' \
  --exclude='var/lib/forgejo/data/repo-archive' \
  --exclude='var/lib/forgejo/data/indexers' \
  -C "$stage" "${staged[@]}" -C / "${include[@]}" || rc=$?
# 1: a live home assistant file changed mid-read
[ "$rc" -le 1 ] || exit "$rc"

systemctl start "${restarted[@]}"
down=0

cp "$stage/$name" "$dest/$name.part"
# the archive is the only copy of /var/lib; flush and read it back
sync -f "$dest"
cmp "$stage/$name" "$dest/$name.part"
mv "$dest/$name.part" "$dest/$name"

# must not fail a finished backup
{ find "$dest" -maxdepth 1 -name "$host-*.tar.zst" -print0 | sort -z | head -z -n -"$keep" | xargs -0r rm -v --; } ||
  echo "retention skipped" >&2
echo "wrote $dest/$name ($(du -h "$dest/$name" | cut -f1))"
