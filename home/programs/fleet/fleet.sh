#!/usr/bin/env bash
set -euo pipefail
repo=${FLEET_REPO:?}
sign_key=${FLEET_SIGN_KEY:?}
ssh_key=${FLEET_SSH_SIGN_KEY:?}
excl=(--filter=':- .gitignore' --exclude=/.git --exclude=/result --exclude=/.claude)
srv_repo=/home/srvcon300user/myrepos/nixos-flake
sys() { echo "$repo#nixosConfigurations.$1.config.system.build.toplevel"; }

srv() { ssh -o ConnectTimeout=10 srvcon300 "$@"; }

unroot_topton() { ssh topton rm -rf "$troots" || echo "fleet: could not remove $troots on the Topton (harmless)"; }

build_and_root() { # build both systems in the Topton's store, then root them there
  local i
  for i in 1 2 3; do
    nix build --eval-store auto --store ssh-ng://topton --no-link "$(sys toptonf12)" "$(sys nuc10ch)"
    topton_rooted=1 # from here on, the exit trap removes $troots on the Topton
    ssh topton mkdir -p "$troots"
    if ssh topton nix-store --add-root "$troots/sys" --realise "$topton" > /dev/null \
    && ssh topton nix-store --add-root "$troots/sys-1" --realise "$nuc" > /dev/null; then
      return 0
    fi
    echo "fleet: build was garbage-collected before it was rooted; building again ($i/3)"
  done
  echo "fleet: could not root the build on the Topton"
  return 1
}

wait_srv() { # wait up to ~10 min for srvcon300 to answer again
  sleep 30
  for _ in $(seq 1 60); do srv true 2>/dev/null && return 0; sleep 10; done
  return 1
}

srv_required=(sshd wireguard-wg0 lanreg rustdesk-signal rustdesk-relay)

srv_healthy() {
  local booted down="" u
  sleep 60
  booted=$(srv readlink -f /run/current-system)
  [ "$booted" = "$1" ] || { echo "srvcon300 booted $booted, expected $1"; return 1; }
  for u in "${srv_required[@]}"; do
    [ "$(srv systemctl is-active "$u" 2>/dev/null)" = active ] || down="$down $u"
  done
  [ -z "$down" ] || { echo "srvcon300: required units not active:$down"; return 1; }
}

srv_update() {
  echo "== srvcon300: syncing tree"
  rsync -a --checksum --delete "${excl[@]}" "$repo/" srvcon300:myrepos/nixos-flake/
  srv git -C "$srv_repo" add -A
  local prev new
  prev=$(srv readlink -f /run/current-system)
  echo "== srvcon300: building + staging for boot (sudo asks for your password)"
  ssh -t srvcon300 sudo nixos-rebuild boot --flake "$srv_repo#srvcon300" --impure
  new=$(srv readlink -f /nix/var/nix/profiles/system)
  if [ "$new" = "$prev" ]; then echo "srvcon300: unchanged"; return 0; fi
  echo "== srvcon300: rebooting into $new"
  ssh -t srvcon300 sudo systemctl reboot || true
  wait_srv || { echo "srvcon300 did not come back within 10 min; check it by hand"; return 1; }
  if srv_healthy "$new"; then echo "srvcon300 healthy"; return 0; fi
  echo "== srvcon300 unhealthy: restoring $prev and rebooting"
  ssh -t srvcon300 "sudo nix-env -p /nix/var/nix/profiles/system --set $prev && sudo $prev/bin/switch-to-configuration boot && sudo systemctl reboot" || true
  wait_srv && echo "srvcon300 back on $(srv readlink -f /run/current-system)"
  return 1
}

publish() { # publish TOPTON NUC: signed targets record (seq + 1), retried on a stale seq
  local attempt bundle cur rc m=$roots/targets.manifest inbox=/home/user/.cache/fleet
  ssh topton mkdir -p "$inbox"
  for attempt in 1 2 3; do
    bundle=$(ssh topton cat /var/lib/fleet/www/targets.json 2>/dev/null) || bundle=""
    cur=0
    [ -z "$bundle" ] || cur=$(jq -r '.manifest | fromjson | .seq' <<< "$bundle")
    jq -n --argjson seq "$((cur + 1))" --arg at "$(date -Is)" --arg t "$1" --arg n "$2" \
      '{seq: $seq, "published-by": "msigf66", "published-at": $at, toptonf12: $t, nuc10ch: $n}' > "$m"
    rm -f "$m.sig"
    ssh-keygen -Y sign -q -f "$ssh_key" -n fleet-targets "$m" < /dev/null
    scp -q "$m" "$m.sig" "topton:$inbox/"
    rc=0
    ssh topton fleet-accept "$inbox/targets.manifest" "$inbox/targets.manifest.sig" /home/user/myrepos/.fleet-incoming || rc=$?
    [ "$rc" = 0 ] && return 0
    [ "$rc" = 76 ] || { echo "fleet: fleet-accept failed (exit $rc); nothing published"; return 1; }
    echo "fleet: seq $((cur + 1)) is stale (attempt $attempt/3); re-reading the targets record"
  done
  echo "fleet: gave up after 3 stale seqs; nothing published"
  return 1
}

update() {
  local no_srv=0
  [ "${1:-}" = --no-srv ] && no_srv=1
  if git -C "$repo" status --porcelain | grep -q '^??'; then
    echo "fleet: untracked files are invisible to the flake build; git add (or add -N) them first:"
    git -C "$repo" status --porcelain | grep '^??'
    exit 1
  fi
  # automatic GC runs here too: root the builds until the Topton pins them
  local cache=${XDG_CACHE_HOME:-$HOME/.cache}
  mkdir -p "$cache"
  roots=$(mktemp -d -p "$cache" fleet.XXXXXX)
  troots=/home/user/.cache/fleet/roots/$(basename "$roots")
  # Topton roots are removed on any exit once created (a failed cleanup is ignored)
  trap 'rm -rf "$roots"; [ -z "${topton_rooted:-}" ] || unroot_topton' EXIT
  echo "== evaluating toptonf12 + nuc10ch"
  local paths topton nuc
  paths=$(nix eval --json "$repo#nixosConfigurations" \
    --apply 'c: map (h: c.${h}.config.system.build.toplevel.outPath) ["toptonf12" "nuc10ch"]')
  topton=$(jq -r '.[0]' <<< "$paths")
  nuc=$(jq -r '.[1]' <<< "$paths")
  echo "== building toptonf12 + nuc10ch on the Topton (all or nothing)"
  build_and_root
  echo "== signing in the Topton's store with the laptop key"
  nix store sign --store ssh-ng://topton --key-file "$sign_key" --recursive "$topton" "$nuc"
  echo "== publishing (waits for a running weekly run)"
  rsync -a --checksum --delete "${excl[@]}" "$repo/" topton:myrepos/.fleet-incoming/
  publish "$topton" "$nuc"
  unroot_topton; topton_rooted=""
  echo "== syncing the NUC's repo copy"
  if rsync -a --checksum --delete "${excl[@]}" "$repo/" nuc:myrepos/nixos-flake/; then
    ssh nuc git -C /home/user/myrepos/nixos-flake add -A
  else
    echo "fleet: NUC unreachable; its repo copy syncs on the next fleet run"
  fi
  [ "$no_srv" = 1 ] || srv_update
  echo "done: boxes apply it within 30 min ('fleet status')"
}

status() {
  echo "targets: $(ssh -o ConnectTimeout=8 topton cat /var/lib/fleet/www/targets.json 2>/dev/null \
    | jq -r '.manifest | fromjson | "seq \(.seq) by \(."published-by") at \(."published-at")"' 2>/dev/null || echo unreachable)"
  for h in topton nuc; do
    printf '%-8s ' "$h"
    ssh -o ConnectTimeout=8 "$h" bash -s <<'EOF' 2>/dev/null || echo unreachable
s=/var/lib/fleet-pull
echo "running=$(readlink -f /run/current-system | cut -c12-43) applied=$(cat $s/applied 2>/dev/null || echo -) failed=$(cat $s/failed 2>/dev/null || echo -) staged=$([ -e $s/pending ] && echo yes || echo no)"
EOF
  done
  printf '%-8s ' srvcon300
  srv 'echo "running=$(readlink -f /run/current-system | cut -c12-43) default=$(readlink -f /nix/var/nix/profiles/system | cut -c12-43)"' 2>/dev/null || echo unreachable
}

case "${1:-update}" in
  status) status ;;
  update) shift || true; update "$@" ;;
  --no-srv) update --no-srv ;;
  *) echo "usage: fleet [update] [--no-srv] | fleet status" >&2; exit 2 ;;
esac
