# Sets up an external disk for the offsite backup (modules/offsite.nix):
# erases it, then a LUKS2 container over the whole disk, opened by lab's key
# and labelled <name>, and ext4 inside it with a marker naming the disk. The
# label is what tells lab which disk was plugged in; the marker is what lets
# the backup write to it.

dev=${1:?usage: lab-offsite-init <device> <name>}
name=${2:?usage: lab-offsite-init <device> <name>}
key=${LAB_OFFSITE_STATE:-/var/lib/lab-offsite}/key
mapper=lab-offsite-init-$name

case " $LAB_OFFSITE_DISKS " in
  *" $name "*) ;;
  *)
    echo "$name is not one of offsite.disks in settings.nix ($LAB_OFFSITE_DISKS)" >&2
    exit 2
    ;;
esac
if [ ! -s "$key" ]; then
  echo "no key at $key yet; it is made on switch (modules/secrets.nix)" >&2
  exit 1
fi
if [ "$(lsblk -dno TYPE "$dev" 2>/dev/null)" != disk ]; then
  echo "$dev is not a whole disk; give the disk, e.g. /dev/sdc, not a partition" >&2
  exit 1
fi
# the system disk and the array's disks are never the one meant
if lsblk -no MOUNTPOINTS,FSTYPE "$dev" | grep -qE '/|linux_raid_member'; then
  echo "$dev is in use (mounted, or part of the array):" >&2
  lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$dev" >&2
  exit 1
fi

lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,LABEL "$dev"
echo
echo "everything on $dev is erased. type $name to go on:"
read -r answer </dev/tty
if [ "$answer" != "$name" ]; then
  echo "not erased" >&2
  exit 1
fi

wipefs --all --quiet "$dev"
cryptsetup luksFormat --batch-mode --type luks2 --label "$name" --key-file "$key" "$dev"
cryptsetup open --key-file "$key" "$dev" "$mapper"
trap 'umount "/run/$mapper" 2>/dev/null || true; cryptsetup close "$mapper" || true; rmdir "/run/$mapper" 2>/dev/null || true' EXIT
# no blocks reserved for root: nothing but the backup writes here. no label:
# the disk's own would put a second /dev/disk/by-label/<name> next to it
mkfs.ext4 -q -m 0 "/dev/mapper/$mapper"
install -d -m 0700 "/run/$mapper"
mount "/dev/mapper/$mapper" "/run/$mapper"
printf '%s\n' "$name" >"/run/$mapper/.lab-offsite"
echo "$dev is $name; unplug it and plug it in again to back up onto it, or \`just offsite $name\`"
