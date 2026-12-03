#!/usr/bin/env bash
set -euo pipefail
dir=${FLEET_DIR:-/var/lib/fleet}
repo=${FLEET_REPO:?}
user=${FLEET_USER:?}
sign_key=${FLEET_SIGN_KEY:?}
ssh_key=${FLEET_SSH_SIGN_KEY:?}
max=${FLEET_MAX_FAILURES:-3}
bump=(flake.lock overlays/claude-desktop/source.json)
umask 002
as_user() { runuser -u "$user" -- "$@"; }
sys() { echo "$repo#nixosConfigurations.$1.config.system.build.toplevel"; }

fails=$(cat "$dir/failures" 2>/dev/null || echo 0)
if [ "$fails" -ge "$max" ]; then
  echo "refusing to run: $fails consecutive failures; clear $dir/failures after investigating"
  exit 1
fi

exec 9>>"$dir/publish.lock"
flock -w "${FLEET_LOCK_WAIT:-1800}" 9 || { echo "publish lock busy (fleet update in progress?)"; exit 1; }
roots=$(mktemp -d -p "$dir" building.XXXXXX)
chown "$user" "$roots"
trap 'rm -rf "$roots"' EXIT

as_user git -C "$repo" add -A
if ! as_user git -C "$repo" diff --cached --quiet HEAD; then
  echo "committing synced/local changes"
  as_user git -C "$repo" -c commit.gpgsign=false commit -qm "chore: save pre bump"
fi
good=$(as_user git -C "$repo" rev-parse HEAD)

fail() {
  echo "$1"
  as_user git -C "$repo" checkout "$good" -- "${bump[@]}" || true
  echo $((fails + 1)) > "$dir/failures"
  exit 1
}

as_user nix flake update --flake "$repo" || fail "flake update failed"
as_user claude-desktop-update "$repo/overlays/claude-desktop/source.json" \
  || echo "claude-desktop refresh failed, continuing with the input bump"

if as_user git -C "$repo" diff --quiet HEAD -- "${bump[@]}"; then
  echo "nothing changed, nothing to publish"
  echo 0 > "$dir/failures"
  exit 0
fi

as_user nix build --out-link "$roots/sys" "$(sys toptonf12)" "$(sys nuc10ch)" \
  || fail "build failed for at least one box: nothing published, lock restored"
topton=$(readlink "$roots/sys")
nuc=$(readlink "$roots/sys-1")

nix store sign --key-file "$sign_key" --recursive "$topton" "$nuc" || fail "signing failed: nothing published, lock restored"

old=$(jq -r '.manifest | fromjson | .seq // 0' "$dir/www/targets.json" 2>/dev/null || echo 0)
m=$roots/targets.manifest
jq -n --argjson seq "$((old + 1))" --arg at "$(date -Is)" --arg t "$topton" --arg n "$nuc" \
  '{seq: $seq, "published-by": "toptonf12", "published-at": $at, toptonf12: $t, nuc10ch: $n}' > "$m"
ssh-keygen -Y sign -q -f "$ssh_key" -n fleet-targets "$m" < /dev/null \
  || fail "signing the targets record failed: nothing published, lock restored"
FLEET_LOCK_HELD=1 fleet-accept "$m" "$m.sig" || fail "fleet-accept failed: nothing published, lock restored"
as_user git -C "$repo" -c commit.gpgsign=false commit -qm "chore: bump lock" -- "${bump[@]}"
echo 0 > "$dir/failures"
