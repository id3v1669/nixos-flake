{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.relayClient;
  hubAddress = "10.100.0.1";
in {
  options.relayClient = {
    enable = lib.mkEnableOption "WireGuard + LAN-IP registry client for the srvcon300 relay";
    name = lib.mkOption {
      type = lib.types.strMatching "[a-z0-9-]{1,32}";
      description = "Registry name; must match the server's peer table.";
    };
    wgAddress = lib.mkOption {
      type = lib.types.str;
      example = "10.100.0.3";
      description = "This box's address on the relay WireGuard net (/24).";
    };
    serverIpFile = lib.mkOption {
      type = lib.types.str;
      description = "File (sops secret) holding srvcon300's public IP.";
    };
    hubPublicKey = lib.mkOption {
      type = lib.types.str;
      default = "PGvGxTlTDC/ZaVoc7WdAQGhXgeFPqhCmuPb5O1jPPgY=";
      description = "srvcon300's WireGuard public key.";
    };
    wgPort = lib.mkOption {
      type = lib.types.port;
      default = 51820;
    };
    registryPort = lib.mkOption {
      type = lib.types.port;
      default = 8473;
    };
  };

  config = lib.mkIf cfg.enable {
    networking.wireguard.interfaces.wg0 = {
      ips = ["${cfg.wgAddress}/24"];
      generatePrivateKeyFile = true;
      privateKeyFile = "/etc/wireguard/wg0.key";
      peers = [
        {
          name = "srvcon300";
          publicKey = cfg.hubPublicKey;
          allowedIPs = ["10.100.0.0/24"];
          persistentKeepalive = 25;
        }
      ];
    };

    systemd.services.relay-wg-endpoint = {
      description = "Point wg0's srvcon300 peer at the relay's public IP (sops)";
      wantedBy = ["wireguard-wg0.service"];
      after = ["wireguard-wg0.service" "wireguard-wg0-peer-srvcon300.service"];
      partOf = ["wireguard-wg0.service"];
      path = [pkgs.wireguard-tools pkgs.coreutils];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        Restart = "on-failure";
        RestartSec = 10;
      };
      script = ''
        ip=$(tr -d '[:space:]' < ${lib.escapeShellArg cfg.serverIpFile})
        wg set wg0 peer ${lib.escapeShellArg cfg.hubPublicKey} endpoint "$ip:${toString cfg.wgPort}"
      '';
    };

    systemd.services.relay-lan-advertise = {
      description = "Report this box's LAN IP to the srvcon300 registry";
      after = ["relay-wg-endpoint.service" "network-online.target"];
      wants = ["network-online.target"];
      path = [pkgs.iproute2 pkgs.curl pkgs.gawk pkgs.coreutils];
      serviceConfig.Type = "oneshot";
      script = ''
        dev=$(ip -4 -o route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<NF;i++) if($i=="dev"){print $(i+1); exit}}')
        cidr=none
        if [ -n "$dev" ] && [ "$dev" != wg0 ]; then
          cidr=$(ip -4 -o addr show dev "$dev" scope global | awk '{print $4; exit}')
          [ -n "$cidr" ] || cidr=none
        fi
        curl --silent --show-error --fail --max-time 5 -X PUT \
          --data-raw "$cidr" "http://${hubAddress}:${toString cfg.registryPort}/${cfg.name}"
        echo "advertised ${cfg.name} = $cidr"
      '';
    };

    systemd.timers.relay-lan-advertise = {
      wantedBy = ["timers.target"];
      timerConfig = {
        OnBootSec = "30s";
        OnUnitActiveSec = "1min";
      };
    };

    networking.networkmanager.settings."connection-ethernet-backup" = {
      match-device = "type:ethernet";
      "ipv4.route-metric" = 700;
    };

    networking.networkmanager.dispatcherScripts = [
      {
        type = "basic";
        source = pkgs.writeShellScript "relay-lan-advertise-hook" ''
          case "$2" in
            up|dhcp4-change|connectivity-change)
              ${pkgs.systemd}/bin/systemctl start --no-block relay-lan-advertise.service ;;
          esac
        '';
      }
    ];
  };
}
