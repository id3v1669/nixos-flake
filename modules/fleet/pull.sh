#!/usr/bin/env bash
set -euo pipefail
host=${FLEET_HOST:?}
signers=${FLEET_ALLOWED_SIGNERS:?}
state=${FLEET_STATE:-/var/lib/fleet-pull}
profile=${FLEET_PROFILE:-/nix/var/nix/profiles/system}
current=${FLEET_CURRENT:-/run/current-system}
force_after=${FLEET_IDLE_FORCE:-86400}
health=${FLEET_HEALTH:?}
mkdir -p "$state"

num() { cat "$state/$1" 2>/dev/null || echo 0; }

is_idle() {
  ! ss -Htn state established '( sport = :21118 or dport = :21117 or sport = :22 )' | grep -q .
}

maybe_reboot() {
  [ -e "$state/staged" ] || return 0
  local age=$(( $(date +%s) - $(stat -c %Y "$state/staged") ))
  if is_idle; then
    echo "idle: rebooting into staged seq $(cat "$state/staged")"
  elif [ "$age" -ge "$force_after" ]; then
    echo "busy, but staged for ${age}s (>= ${force_after}s): rebooting anyway"
  else
    echo "staged seq $(cat "$state/staged") waits: box is busy"
    return 0
  fi
  systemctl --no-block reboot
}

targets="" cache=""
for c in ${FLEET_CACHES:?}; do
  if targets=$(curl -fsS --max-time 10 "$c/targets.json"); then cache=$c; break; fi
  targets=""
done
if [ -z "$cache" ]; then
  echo "no fleet cache reachable; retrying next run"
  maybe_reboot; exit 0
fi

authentic() {
  local m=$state/targets.manifest s=$state/targets.sig principal
  jq -j '.manifest // ""' <<< "$targets" > "$m" 2>/dev/null || return 1
  jq -j '.signature // ""' <<< "$targets" > "$s" 2>/dev/null || return 1
  principal=$(ssh-keygen -Y find-principals -s "$s" -f "$signers" 2>/dev/null) || return 1
  ssh-keygen -Y verify -f "$signers" -I "$principal" -n fleet-targets -s "$s" < "$m" > /dev/null 2>&1 || return 1
  [ "$(jq -r '."published-by"' "$m" 2>/dev/null)" = "$principal" ]
}
if ! authentic; then
  echo "unauthenticated targets record ignored (from $cache)"
  maybe_reboot; exit 0
fi
targets=$(cat "$state/targets.manifest")

seq=$(jq -r '.seq' <<< "$targets")
if ! [[ $seq =~ ^[0-9]+$ ]]; then echo "malformed targets.json (seq=$seq); retrying next run"; maybe_reboot; exit 0; fi
target=$(jq -r --arg h "$host" '.[$h] // empty' <<< "$targets")
if [ -z "$target" ] || [ "$seq" -le "$(num applied)" ] || [ "$seq" -le "$(num failed)" ] || [ -e "$state/pending" ]; then
  maybe_reboot; exit 0
fi

echo "seq $seq: fetching $target from $cache"
root="$state/target-root"
trap 'rm -f "$root"' EXIT
rooted=""
for i in 1 2 3; do
  if ! err=$(nix copy --option narinfo-cache-positive-ttl 0 --from "$cache" "$target" 2>&1); then
    echo "$err" >&2
    if grep -q 'lacks a signature' <<< "$err"; then
      echo "seq $seq rejected: $target is not signed by a trusted key"
      echo "$seq" > "$state/failed"; exit 1
    fi
    echo "seq $seq: fetch failed; retrying next run"; exit 1
  fi
  if nix-store --add-root "$root" --realise "$target" > /dev/null; then rooted=1; break; fi
  echo "seq $seq: download was garbage-collected before it was rooted; fetching again ($i/3)"
done
[ -n "$rooted" ] || { echo "seq $seq: could not root the download; retrying next run"; exit 1; }
if ! nix store verify --recursive --no-contents "$target"; then
  echo "seq $seq rejected: $target is not fully signed by a trusted key"
  echo "$seq" > "$state/failed"; exit 1
fi

cur=$(readlink -f "$current")

restore_cur() {
  echo "seq $seq failed ($2); restoring $cur"
  local rc=1
  if nix-env -p "$profile" --set "$cur"; then
    rc=0; "$cur/bin/switch-to-configuration" "$1" || rc=$?
  fi
  if [ "$rc" = 0 ] || { [ "$rc" = 4 ] && [ "$1" = switch ]; }; then
    echo "$seq" > "$state/failed"
    return 0
  fi
  printf 'seq=%s\ngood_sys=%s\nnew_sys=%s\nrestore_failed=1\n' "$seq" "$cur" "$target" > "$state/pending"
  echo "seq $seq: RESTORING $cur FAILED; pending record kept, the boot verifier restores it after the next boot"
  return 1
}
if [ "$target" = "$cur" ]; then echo "$seq" > "$state/applied"; echo "already running seq $seq"; exit 0; fi

if [ "$(readlink -f "$target/kernel")" = "$(readlink -f "$cur/kernel")" ] \
&& [ "$(readlink -f "$target/initrd")" = "$(readlink -f "$cur/initrd")" ]; then
  nix-env -p "$profile" --set "$target"
  rc=0; "$target/bin/switch-to-configuration" switch || rc=$?
  # 4 = some units failed to (re)start; the health check decides
  if { [ "$rc" = 0 ] || [ "$rc" = 4 ]; } && "$health" 120; then
    echo "$seq" > "$state/applied"; echo "applied seq $seq live"; exit 0
  fi
  restore_cur switch "switch rc $rc or unhealthy" || true
  exit 1
fi

nix-env -p "$profile" --set "$target"
if ! "$target/bin/switch-to-configuration" boot; then
  restore_cur boot "staging failed" || true
  exit 1
fi
printf 'seq=%s\ngood_sys=%s\nnew_sys=%s\n' "$seq" "$cur" "$target" > "$state/pending"
echo "$seq" > "$state/staged"
echo "seq $seq staged for next boot (kernel/initrd changed)"
maybe_reboot
