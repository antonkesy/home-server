# The array, mirrored onto one offsite disk (modules/offsite.nix): started by
# udev when a listed disk is plugged in, or by `just offsite <name>`. Opens the
# disk's LUKS container with lab's key, mirrors $LAB_STORAGE into storage/ on
# it, closes it again and says so on the start page. A mirror: what was
# deleted on the array is deleted on the disk too, so the older disk of the
# rotation is the one that still has it.
#
# For the start page: $run/state is "<state> <disk> <epoch>", running, ok or
# failed; $run/progress is rsync's last progress line. $state_dir/<disk> is
# touched on success, its mtime the time of the backup.

name=${1:?usage: lab-offsite <disk>}
run=${LAB_OFFSITE_RUN:-/run/lab-offsite}
state_dir=${LAB_OFFSITE_STATE:-/var/lib/lab-offsite}
key=$state_dir/key
mapper=lab-offsite-$name
mnt=$run/mnt

case " $LAB_OFFSITE_DISKS " in
  *" $name "*) ;;
  *)
    echo "$name is not one of the offsite disks ($LAB_OFFSITE_DISKS)" >&2
    exit 2
    ;;
esac

install -d -m 0755 "$run"
say() { printf '%s %s %s\n' "$1" "$name" "$(date +%s)" >"$run/state"; }

opened=0
mounted=0
cleanup() {
  rc=$?
  if [ "$mounted" = 1 ]; then umount "$mnt" || rc=1; fi
  if [ "$opened" = 1 ]; then cryptsetup close "$mapper" || rc=1; fi
  if [ "$rc" = 0 ]; then say ok; else say failed; fi
  rm -f "$run/progress"
  exit "$rc"
}
trap cleanup EXIT

say running

# the array has to be there and whole: an empty source would empty the disk
if ! mountpoint -q "$LAB_STORAGE"; then
  echo "$LAB_STORAGE is not mounted" >&2
  exit 1
fi
read -ra dirs <<<"$LAB_STORAGE_DIRS"
for d in "${dirs[@]}"; do
  if [ ! -d "$LAB_STORAGE/$d" ]; then
    echo "$LAB_STORAGE/$d is missing; not mirroring a partial array" >&2
    exit 1
  fi
done

# udev starts this as the disk appears; its by-label link may lag a moment
dev=/dev/disk/by-label/$name
for _ in $(seq 20); do
  [ -e "$dev" ] && break
  sleep 0.5
done
if [ ! -e "$dev" ]; then
  echo "no disk labelled $name" >&2
  exit 1
fi
if [ "$(blkid -o value -s TYPE "$dev")" != crypto_LUKS ]; then
  echo "$dev is labelled $name but is no LUKS container; set it up with \`just offsite-init\`" >&2
  exit 1
fi

if [ ! -e "/dev/mapper/$mapper" ]; then
  cryptsetup open --key-file "$key" "$dev" "$mapper"
fi
opened=1
install -d -m 0700 "$mnt"
# a disk pulled out mid-run is checked before it is written to again
e2fsck -p "/dev/mapper/$mapper" || [ $? -le 1 ]
mount -o noatime "/dev/mapper/$mapper" "$mnt"
mounted=1

# set up by `just offsite-init`; a disk opened by the key but set up another
# way is not written to
if [ "$(cat "$mnt/.lab-offsite" 2>/dev/null)" != "$name" ]; then
  echo "$name has no .lab-offsite marker naming it; set it up with \`just offsite-init\`" >&2
  exit 1
fi

# all that is on the disk is the mirror, so what it can hold is what is used
# on it and what is free
used=$(df --output=used -B1 "$LAB_STORAGE" | tail -n 1)
read -r disk_used disk_free < <(df --output=used,avail -B1 "$mnt" | tail -n 1)
have=$((disk_used + disk_free))
if [ "$used" -gt "$have" ]; then
  echo "$name holds $((have / 1000000000)) GB, the array has $((used / 1000000000)) GB on it" >&2
  exit 1
fi

echo "mirroring $LAB_STORAGE onto $name"
install -d -m 0755 "$mnt/storage"
# the group, the setgid bit and the default acls go along, so a restore is
# the array as it was (modules/storage.nix). --no-inc-recursive, so the
# progress is of the whole and not of what has been listed so far. 24 is
# files that vanished while being read, which is no failure
# rsync ends each progress line with a carriage return
set +e
rsync -aHAX --numeric-ids --delete --exclude=/lost+found \
  --info=progress2 --no-inc-recursive \
  "$LAB_STORAGE/" "$mnt/storage/" |
  while IFS= read -r -d $'\r' line; do
    line=${line//$'\n'/}
    [ -n "$line" ] && printf '%s\n' "$line" >"$run/progress"
  done
rc=${PIPESTATUS[0]}
set -e
[ "$rc" = 0 ] || [ "$rc" = 24 ] || exit "$rc"

date --iso-8601=seconds >"$mnt/.lab-offsite-last"
sync -f "$mnt"
touch "$state_dir/$name"
echo "$name is up to date ($(df -h --output=used "$mnt" | tail -n 1 | tr -d ' ') on it); closing it"
