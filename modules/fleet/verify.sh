#!/usr/bin/env bash
set -euo pipefail
state=${FLEET_STATE:-/var/lib/fleet-pull}
profile=${FLEET_PROFILE:-/nix/var/nix/profiles/system}
current=${FLEET_CURRENT:-/run/current-system}
health=${FLEET_HEALTH:?}

[ -e "$state/pending" ] || { echo "nothing pending"; exit 0; }
get() { grep -E "^$1=" "$state/pending" | head -1 | cut -d= -f2- || true; }
seq=$(get seq); good=$(get good_sys); new=$(get new_sys)
booted=$(readlink -f "$current")

restore() {
  if nix-env -p "$profile" --set "$good" && "$good/bin/switch-to-configuration" boot; then
    echo "$seq" > "$state/failed"
    rm -f "$state/pending" "$state/staged"
    echo "seq $seq failed ($1); $good is the boot default again"
    return 0
  fi
  grep -qx 'restore_failed=1' "$state/pending" || echo restore_failed=1 >> "$state/pending"
  echo "seq $seq failed ($1) and RESTORING $good FAILED; keeping recovery state for the next boot"
  return 1
}

if [ -n "$(get restore_failed)" ]; then
  restore "retrying a failed restore" || exit 1
  [ "$booted" = "$(readlink -f "$good")" ] || systemctl --no-block reboot
  exit 0
fi

if [ "$booted" != "$new" ]; then
  restore "booted $booted, not the staged $new" || exit 1
  exit 0
fi

if "$health"; then
  echo "$seq" > "$state/applied"
  rm -f "$state/pending" "$state/staged"
  echo "seq $seq verified healthy"
  exit 0
fi

restore "health checks" || exit 1
systemctl --no-block reboot
exit 1
