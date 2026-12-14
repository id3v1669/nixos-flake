{
  pkgs,
  config,
  uservars,
  hostname,
  ...
}: {
  sops.secrets.rustdesk-pass = {
    sopsFile = ./../secrets + "/${hostname}/rustdesk.enc.yaml";
    owner = uservars.name;
  };

  environment.systemPackages = [pkgs.rustdesk-drm];

  networking.firewall.allowedTCPPorts = [21118];
  systemd.services.rustdesk = {
    description = "RustDesk remote desktop (unattended, root service)";
    wantedBy = ["multi-user.target"];
    requires = ["network.target"];
    after = ["systemd-user-sessions.service" "network.target"];
    path = ["/run/wrappers" pkgs.coreutils pkgs.gawk pkgs.getent pkgs.procps pkgs.which pkgs.systemd pkgs.gnugrep];
    environment = {
      PULSE_LATENCY_MSEC = "60";
      PIPEWIRE_LATENCY = "1024/48000";
    };
    serviceConfig = {
      Type = "simple";
      LimitNOFILE = 100000;
      TimeoutStopSec = 30;
      ExecStartPre = "${pkgs.writeShellScript "rustdesk-setup" ''
        conf=$(mktemp)
        srv=$(tr -d '[:space:]' < ${config.sops.secrets.srvcon300_ip.path})
        cat > "$conf" <<EOF
        rendezvous_server = '$srv:21116'
        nat_type = 1
        serial = 0

        [options]
        custom-rendezvous-server = '$srv'
        relay-server = '$srv'
        key = 'cerjvuAR+7Gi105ctY0t0HJgGXvnprQKLqn8uoiEQD4='
        approve-mode = 'password'
        direct-server = 'Y'
        direct-access-port = '21118'
        allow-drm-capture = 'Y'
        EOF
        install -d -m 700 /root/.config/rustdesk
        install -m 600 "$conf" /root/.config/rustdesk/RustDesk2.toml
        install -d -m 700 -o ${uservars.name} -g users /home/${uservars.name}/.config/rustdesk
        install -m 600 -o ${uservars.name} -g users "$conf" /home/${uservars.name}/.config/rustdesk/RustDesk2.toml
        rm -f "$conf"
      ''}";
      ExecStart = "${pkgs.rustdesk-drm}/bin/rustdesk --service";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  systemd.tmpfiles.rules = map (d: "d /home/${uservars.name}/${d} 0755 ${uservars.name} users -") [
    ".local"
    ".local/share"
    ".local/share/logs"
    ".local/share/logs/RustDesk"
  ];

  systemd.services.rustdesk-pass = {
    description = "Seed rustdesk permanent password";
    wantedBy = ["multi-user.target"];
    after = ["rustdesk.service"];
    wants = ["rustdesk.service"];
    environment = {
      HOME = "/home/${uservars.name}";
      XDG_CONFIG_HOME = "/home/${uservars.name}/.config";
      XDG_RUNTIME_DIR = "/run/user/1000";
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for i in $(seq 1 30); do
        if ${pkgs.rustdesk-drm}/bin/rustdesk --password "$(cat ${config.sops.secrets.rustdesk-pass.path})" 2>/dev/null | grep -q Done; then
          exit 0
        fi
        sleep 5
      done
      echo "session rustdesk not reachable; password not seeded" >&2
      exit 1
    '';
  };
}
