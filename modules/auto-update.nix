{
  config,
  pkgs,
  uservars,
  hostname,
  ...
}: let
  repo = "/home/${uservars.name}/myrepos/nixos-flake";
  stateDir = "/var/lib/flake-autoupdate";

  wgAddr = config.relayClient.wgAddress;
  relayIpFile = config.sops.secrets.srvcon300_ip.path;
  rustdeskPort = "21118";

  maxFailures = 3;

  healthWait = 240;

  health = pkgs.writeShellApplication {
    name = "flake-autoupdate-health";
    runtimeInputs = with pkgs; [openssh iproute2 systemd wireguard-tools];
    text = ''
      wait_for=''${1:-${toString healthWait}}
      deadline=$(( $(date +%s) + wait_for ))

      check_ssh() {
        ssh-keyscan -T 5 -p 22 ${wgAddr} 2>/dev/null \
          | grep -qE '(ssh-ed25519|ssh-rsa|ecdsa-sha2)'
      }

      check_rustdesk_port() {
        ss -ltn | grep -q ':${rustdeskPort} '
      }

      check_rustdesk_relay() {
        ss -tn state established 2>/dev/null | grep -qF "$(tr -d '[:space:]' < ${relayIpFile}):"
      }

      failed=""
      for name in check_ssh check_rustdesk_port check_rustdesk_relay; do
        until "$name"; do
          if [ "$(date +%s)" -ge "$deadline" ]; then
            failed="$failed $name"
            break
          fi
          sleep 5
        done
      done

      echo "soft: wg handshakes: $(wg show wg0 latest-handshakes 2>&1 | tr '\n' ' ')"
      echo "soft: rustdesk service: $(systemctl is-active rustdesk.service 2>&1 || true)"

      if [ -n "$failed" ]; then
        echo "health FAILED:$failed"
        exit 1
      fi
      echo "health OK: ssh on ${wgAddr}, rustdesk port ${rustdeskPort}, relay srvcon300"
    '';
  };

  asUser = "runuser -u ${uservars.name} --";
in {
  boot.loader.systemd-boot.bootCounting = {
    enable = true;
    tries = 3;
  };

  systemd.tmpfiles.rules = ["d ${stateDir} 0700 root root -"];

  environment.systemPackages = [health];

  systemd.services.flake-autoupdate = {
    description = "Weekly flake bump with health-verified rollback";
    restartIfChanged = false;
    unitConfig.X-StopOnRemoval = false;
    path = with pkgs; [git nix nixos-rebuild util-linux systemd health claude-desktop-update];
    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "3h";
    };
    script = ''
      set -euo pipefail
      state=${stateDir}
      repo=${repo}

      bump_paths=(flake.lock overlays/claude-desktop/source.json)

      fail_count=$(cat "$state/failures" 2>/dev/null || echo 0)
      if [ "$fail_count" -ge ${toString maxFailures} ]; then
        echo "refusing to run: $fail_count consecutive failures; clear $state/failures after investigating"
        exit 1
      fi

      if [ -f "$state/pending" ]; then
        echo "refusing to run: a previous bump is still awaiting verification"
        exit 1
      fi

      if ${asUser} git -C "$repo" status --porcelain | grep -q '^??'; then
        echo "refusing to run: untracked files present in $repo"
        ${asUser} git -C "$repo" status --porcelain | grep '^??'
        exit 1
      fi

      if ! ${asUser} git -C "$repo" diff --quiet HEAD; then
        echo "committing pre-existing tracked changes"
        ${asUser} git -C "$repo" -c commit.gpgsign=false commit -aqm "chore: save pre bump"
      fi

      good_commit=$(${asUser} git -C "$repo" rev-parse HEAD)
      current_sys=$(readlink -f /run/current-system)
      profile_sys=$(readlink -f /nix/var/nix/profiles/system)
      if [ "$profile_sys" != "$current_sys" ]; then
        echo "refusing to run: running system $current_sys is not the profile default $profile_sys"
        exit 1
      fi
      good_gen=$(basename "$(readlink /nix/var/nix/profiles/system)" | sed 's/system-//;s/-link//')

      write_pending() {
        {
          echo "good_commit=$good_commit"
          echo "good_gen=$good_gen"
          echo "good_sys=$current_sys"
          echo "new_sys=''${new_sys:-}"
          echo "fail_count=$fail_count"
          [ -z "''${1:-}" ] || echo "force_revert=1"
        } > "$state/pending"
      }

      restore_profile() {
        [ "$(readlink -f /nix/var/nix/profiles/system)" != "$current_sys" ] || return 0
        nix-env -p /nix/var/nix/profiles/system --set "$current_sys" || return 1
        /nix/var/nix/profiles/system/bin/switch-to-configuration "$1" || return 1
      }

      fail_bump() {
        echo "$2"
        if ! restore_profile "$1"; then
          echo "restoring $current_sys FAILED; leaving recovery state for the next boot"
          write_pending force
        fi
        ${asUser} git -C "$repo" checkout -- "''${bump_paths[@]}" || true
        echo $(( fail_count + 1 )) > "$state/failures"
        exit 1
      }

      echo "updating flake inputs"
      ${asUser} nix flake update --flake "$repo"

      echo "refreshing pinned claude-desktop release"
      ${asUser} claude-desktop-update "$repo/overlays/claude-desktop/source.json" \
        || echo "claude-desktop refresh failed, continuing with the input bump"

      if ${asUser} git -C "$repo" diff --quiet HEAD -- "''${bump_paths[@]}"; then
        echo "nothing changed, nothing to do"
        exit 0
      fi

      echo "building new system"
      if ! new_sys=$(nix build --no-link --print-out-paths \
            "$repo#nixosConfigurations.${hostname}.config.system.build.toplevel"); then
        echo "build failed, restoring lock"
        ${asUser} git -C "$repo" checkout -- "''${bump_paths[@]}"
        echo $(( fail_count + 1 )) > "$state/failures"
        exit 1
      fi

      if [ "$new_sys" = "$current_sys" ]; then
        echo "new inputs produce an identical system; committing lock without applying"
        ${asUser} git -C "$repo" -c commit.gpgsign=false commit -qm "chore: bump lock" -- "''${bump_paths[@]}"
        echo 0 > "$state/failures"
        exit 0
      fi

      if [ "$(readlink -f "$new_sys/kernel")" = "$(readlink -f "$current_sys/kernel")" ] \
      && [ "$(readlink -f "$new_sys/initrd")" = "$(readlink -f "$current_sys/initrd")" ]; then
        echo "kernel and initrd unchanged, switching without reboot"
        if ! nixos-rebuild switch --flake "$repo#${hostname}"; then
          fail_bump switch "switch failed, restoring the running system"
        fi
        if flake-autoupdate-health 120; then
          echo "healthy after switch, committing lock"
          ${asUser} git -C "$repo" -c commit.gpgsign=false commit -qm "chore: bump lock" -- "''${bump_paths[@]}"
          echo 0 > "$state/failures"
          exit 0
        fi
        fail_bump switch "unhealthy after switch, restoring the running system"
      fi

      echo "kernel or initrd changed, staging for reboot"
      if ! nixos-rebuild boot --flake "$repo#${hostname}"; then
        fail_bump boot "boot staging failed, restoring the profile and lock"
      fi

      write_pending

      echo "rebooting into the new generation"
      systemctl --no-block reboot
    '';
  };

  systemd.timers.flake-autoupdate = {
    description = "Weekly flake bump";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "Sun 04:00";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };

  systemd.services.flake-autoupdate-verify = {
    description = "Verify a pending flake bump, or roll it back";
    path = with pkgs; [git nix nixos-rebuild util-linux systemd health];
    before = ["boot-complete.target"];
    requiredBy = ["boot-complete.target"];
    wantedBy = ["multi-user.target"];
    after = ["network-online.target"];
    wants = ["network-online.target"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = toString (healthWait + 300);
    };
    script = ''
      set -euo pipefail
      state=${stateDir}
      repo=${repo}
      bump_paths=(flake.lock overlays/claude-desktop/source.json)

      if [ ! -f "$state/pending" ]; then
        echo "no bump pending, nothing to verify"
        exit 0
      fi

      read_state() {
        grep -E "^$1=" "$state/pending" 2>/dev/null | head -1 | cut -d= -f2- || true
      }
      good_commit=$(read_state good_commit)
      good_gen=$(read_state good_gen)
      good_sys=$(read_state good_sys)
      new_sys=$(read_state new_sys)
      force_revert=$(read_state force_revert)
      fail_count=$(read_state fail_count)
      fail_count=''${fail_count:-0}
      booted_sys=$(readlink -f /run/current-system)

      restore_good() {
        if [ -n "$good_commit" ]; then
          ${asUser} git -C "$repo" checkout "$good_commit" -- "''${bump_paths[@]}" || true
          ${asUser} git -C "$repo" -c commit.gpgsign=false commit -qm "chore: revert failed lock bump" -- "''${bump_paths[@]}" || true
        fi
        if [ -n "$good_sys" ] && [ -e "$good_sys" ]; then
          nix-env -p /nix/var/nix/profiles/system --set "$good_sys"
          /nix/var/nix/profiles/system/bin/switch-to-configuration boot
        elif [ -n "$good_gen" ]; then
          nix-env -p /nix/var/nix/profiles/system --switch-generation "$good_gen"
          /nix/var/nix/profiles/system/bin/switch-to-configuration boot
        else
          nixos-rebuild boot --rollback || true
        fi
        rm -f "$state/pending"
        echo "failed at $(date -Is) ($1), reverted to generation $good_gen" > "$state/last-failure"
        echo $(( fail_count + 1 )) > "$state/failures"
      }

      if [ -n "$force_revert" ]; then
        echo "updater left recovery state (its own restore failed), reverting"
        restore_good "updater restore failed"
        [ "$booted_sys" = "$good_sys" ] || systemctl --no-block reboot
        exit 0
      fi

      if [ -n "$new_sys" ] && [ "$booted_sys" != "$new_sys" ]; then
        echo "booted $booted_sys, not the bumped $new_sys: bootloader fallback, bump failed"
        restore_good "boot fallback"
        exit 0
      fi

      if flake-autoupdate-health; then
        echo "bump verified healthy, committing lock"
        ${asUser} git -C "$repo" -c commit.gpgsign=false commit -qm "chore: bump lock" -- "''${bump_paths[@]}" || true
        rm -f "$state/pending"
        echo 0 > "$state/failures"
        exit 0
      fi

      echo "bump FAILED health checks, reverting"
      restore_good "health checks"

      systemctl --no-block reboot
      exit 1
    '';
  };
}
