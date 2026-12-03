#!/usr/bin/env bash
set -euo pipefail
dir=${FLEET_DIR:-/var/lib/fleet}
gc=${FLEET_GCROOTS:-/nix/var/nix/gcroots/fleet}
repo=${FLEET_REPO:?}
signers=${FLEET_ALLOWED_SIGNERS:?}
manifest=${1:?usage: fleet-accept MANIFEST SIG [TREE]}
sig=${2:?usage: fleet-accept MANIFEST SIG [TREE]}
incoming=${3:-}
umask 002

if ! principal=$(ssh-keygen -Y find-principals -s "$sig" -f "$signers") \
|| ! ssh-keygen -Y verify -f "$signers" -I "$principal" -n fleet-targets -s "$sig" < "$manifest"; then
  echo "fleet-accept: $manifest is not signed by a fleet publisher" >&2; exit 3
fi
by=$(jq -r '."published-by"' "$manifest")
[ "$by" = "$principal" ] || { echo "fleet-accept: published-by '$by' but signed by '$principal'" >&2; exit 3; }
seq=$(jq -r '.seq' "$manifest")
topton=$(jq -r '.toptonf12' "$manifest")
nuc=$(jq -r '.nuc10ch' "$manifest")

if [ -z "${FLEET_LOCK_HELD:-}" ]; then
  exec 9>>"$dir/publish.lock"
  flock -w "${FLEET_LOCK_WAIT:-1800}" 9 || { echo "fleet-accept: publish lock busy (weekly run in progress?)" >&2; exit 75; }
fi

old=$(jq -r '.manifest | fromjson | .seq // 0' "$dir/www/targets.json" 2>/dev/null || echo 0)
[ "$seq" = "$((old + 1))" ] || { echo "fleet-accept: stale seq, current is $old" >&2; exit 76; }

for p in "$topton" "$nuc"; do
  [ -x "$p/bin/switch-to-configuration" ] || { echo "fleet-accept: $p is not a system in this store" >&2; exit 2; }
done

ln -sfn "$topton" "$gc/toptonf12"
ln -sfn "$nuc" "$gc/nuc10ch"

jq -n --rawfile m "$manifest" --rawfile s "$sig" '{manifest: $m, signature: $s}' > "$dir/www/.targets.json.tmp"
mv -f "$dir/www/.targets.json.tmp" "$dir/www/targets.json"
echo "published seq $seq by $principal"

if [ -n "$incoming" ]; then
  rsync -a --checksum --delete --filter=':- .gitignore' --exclude=/.git --exclude=/result --exclude=/.claude "$incoming/" "$repo/"
  git -C "$repo" add -A
  echo "repo copy synced from $incoming"
fi
