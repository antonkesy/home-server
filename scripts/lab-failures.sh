# What failed on lab over the last LAB_FAILURES_DAYS days, for the start
# page (modules/overview.nix): systemd's "Failed with result" lines in the
# journal, by unit. The failed units alone would not do: a switch resets them
# (switch-to-configuration's reset-failed), and a oneshot that failed is
# inactive again by the next look. A unit is still failing while it is failed
# now, or while nothing has started or finished well since its last failure;
# a template's instances count as one unit, each failing on its own.

# systemd's catalog ids: unit failed, unit started, unit succeeded
failed=d9b373ed55a64feb8242e02dbe79a49c
started=39f53479d3a045ac8e11786248231fbf
succeeded=7ad2d189f7e94e70a38c781354912448

# _PID=1: the system manager's, not the user managers'
groups=$(
  journalctl --quiet --output=json --output-fields=UNIT,UNIT_RESULT \
    --since="-${LAB_FAILURES_DAYS}d" _PID=1 MESSAGE_ID="$failed" |
    jq -sc '
      map({
        instance: .UNIT,
        unit: (.UNIT | sub("@[^.]*\\."; "@.")),
        result: .UNIT_RESULT,
        at: (.__REALTIME_TIMESTAMP | tonumber / 1e6 | floor),
        cursor: .__CURSOR
      })
      | group_by(.unit)
      | map(last + {count: length})
      | .[]'
)

units=()
while IFS= read -r g; do
  [ -n "$g" ] || continue
  instance=$(jq -r .instance <<<"$g")
  unit=$(jq -r .unit <<<"$g")
  failing=false
  if systemctl --quiet is-failed "$instance"; then
    failing=true
  elif [ "$instance" = "$unit" ]; then
    # the cursor, not the time: a crash within the second it started in
    # would otherwise count as having started since
    cursor=$(jq -r .cursor <<<"$g")
    since=$(journalctl --quiet --output=cat --lines=1 --after-cursor="$cursor" \
      _PID=1 UNIT="$unit" MESSAGE_ID="$started" MESSAGE_ID="$succeeded")
    [ -n "$since" ] || failing=true
  fi
  units+=("$(jq -c --argjson failing "$failing" \
    '{unit: (.unit | sub("\\.service$"; "")), result, count, last: .at, failing: $failing}' <<<"$g")")
done <<<"$groups"

# failing first, then the latest
printf '%s\n' "${units[@]}" |
  jq -sc --argjson days "$LAB_FAILURES_DAYS" \
    '{days: $days, units: (map(select(. != null)) | sort_by([(.failing | not), -.last]))}'
