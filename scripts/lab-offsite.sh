# the offsite disks' state, for the start page's Offsite card and page and
# for `just backup-offsite` (modules/offsite.nix). nothing here touches the
# array's disks: sysfs, the mount table, systemd and the journal only
#
#   lab-offsite status        json: each disk, a running backup, spare disks
#   lab-offsite check         the card's line; exit 1 when a disk is due or failed
#   lab-offsite spare         whole disks that could become an offsite disk
#   lab-offsite start <disk>  its backup, in the background
#
# LAB_OFFSITE_DISKS (space separated), LAB_OFFSITE_EVERY_DAYS and
# LAB_OFFSITE_STAMPS (a file per disk, touched by a successful backup) come
# from the module

read -ra disks <<<"$LAB_OFFSITE_DISKS"
interval=$((LAB_OFFSITE_EVERY_DAYS * ${#disks[@]} * 86400))

unit() { printf 'borgbackup-job-%s.service' "$1"; }
mnt() { printf '/mnt/offsite/%s' "$1"; }
running() { systemctl is-active -q "$(unit "$1")" || [ "$(systemctl show -p ActiveState --value "$(unit "$1")")" = activating ]; }
listed() { printf '%s\n' "${disks[@]}" | grep -qx -- "$1"; }

# whole disks with nothing on them mounted, no array member and no swap:
# never the system disk, the array's two (on usb too) or zram. an offsite
# disk is ext4 labelled with its name, so it is spare too until it is in use
spare() {
  local d type parts
  while read -r d type; do
    [ "$type" = disk ] || continue
    # read whole before grep: with pipefail, grep -q leaving early would
    # fail lsblk on SIGPIPE, and a disk in use would count as spare
    parts=$(lsblk -nro FSTYPE,MOUNTPOINTS "$d")
    grep -qE '^(linux_raid_member|swap)|[[:space:]]/' <<<"$parts" && continue
    echo "$d"
  done < <(lsblk -dnpo NAME,TYPE)
}

status() {
  local now d last result since used size log spares=() s
  now=$(date +%s)
  local items=()
  for d in "${disks[@]}"; do
    last=null
    [ -e "$LAB_OFFSITE_STAMPS/$d" ] && last=$(stat -c %Y "$LAB_OFFSITE_STAMPS/$d")
    # a failed run leaves the unit failed until the next run, or a switch
    # or reboot; one that went well is unloaded, its stamp is what is left
    result=null
    [ "$last" != null ] && result='"success"'
    systemctl is-failed -q "$(unit "$d")" && result='"failed"'
    since=null used=null size=null log='[]'
    if running "$d"; then
      since=$(systemctl show -p ActiveEnterTimestamp --value --timestamp=unix "$(unit "$d")")
      since=${since#@}
      log=$(journalctl -q -u "$(unit "$d")" --since "@$since" -o cat -n 5 --no-pager | jq -R . | jq -s .)
      result=null
    fi
    if mountpoint -q "$(mnt "$d")"; then
      read -r used size < <(df -B1 --output=used,size "$(mnt "$d")" | tail -n 1)
    fi
    items+=("$(jq -n --arg name "$d" --argjson last "$last" --argjson result "$result" \
      --argjson running "$(running "$d" && echo true || echo false)" \
      --argjson since "${since:-null}" --argjson log "$log" \
      --argjson plugged "$([ -e "/dev/disk/by-label/$d" ] && echo true || echo false)" \
      --argjson mounted "$(mountpoint -q "$(mnt "$d")" && echo true || echo false)" \
      --argjson used "$used" --argjson size "$size" \
      --argjson due "$([ "$last" = null ] || [ $((now - last)) -gt "$interval" ] && echo true || echo false)" \
      '{$name, $last, $result, $running, $since, $log, $plugged, $mounted, $used, $size, $due}')")
  done
  # spare disks that are not one of ours: a new disk, to be set up in a terminal
  while read -r s; do
    [ -n "$s" ] || continue
    listed "$(lsblk -dno LABEL "$s" | head -n 1)" && continue
    spares+=("$(lsblk -Jdbo NAME,MODEL,SERIAL,SIZE "$s" | jq --arg labels "$(lsblk -nro LABEL "$s" | grep . | paste -sd, || true)" \
      '.blockdevices[0] + {labels: ($labels | split(",") | map(select(. != "")))}')")
  done < <(spare)
  jq -n --argjson disks "$(printf '%s\n' "${items[@]}" | jq -s .)" \
    --argjson spare "$(printf '%s\n' "${spares[@]}" | jq -s 'map(select(. != null))')" \
    --argjson array "$(df -B1 --output=used "$LAB_STORAGE" | tail -n 1)" \
    --argjson everyDays "$LAB_OFFSITE_EVERY_DAYS" --argjson now "$now" \
    '{$now, $everyDays, $array, $disks, $spare,
      next: ($disks | sort_by(.last // 0) | .[0].name)}'
}

check() {
  local s
  s=$(status)
  jq -r '
    (.disks | map(select(.running)) | .[0]) as $r
    | (.disks | map(select(.result != null and .result != "success")) | .[0]) as $f
    | (.disks | map(select(.due)) | .[0]) as $d
    | if $r then "backing up onto \($r.name)"
      elif $f then "\($f.name): last backup failed"
      elif $d then "\($d.name) is due"
      else "next: \(.next)" end' <<<"$s"
  jq -e '(.disks | any(.running)) or ((.disks | any(.due or (.result != null and .result != "success"))) | not)' <<<"$s" >/dev/null
}

start() {
  local d=${1:-}
  listed "$d" || { echo "$d is not in offsite.disks in settings.nix" >&2; return 2; }
  if running "$d"; then echo "$d is backing up already"; return 0; fi
  [ -e "/dev/disk/by-label/$d" ] || { echo "$d is not plugged in" >&2; return 3; }
  systemctl start --no-block "$(unit "$d")"
  echo "backing up onto $d in the background"
}

case ${1:-} in
  status) status ;;
  check) check ;;
  spare) spare ;;
  start) start "${2:-}" ;;
  *)
    echo "usage: lab-offsite status | check | spare | start <disk>" >&2
    exit 2
    ;;
esac
