{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.telegramWg;
  # Official Telegram IPv4 ranges (https://core.telegram.org/resources/cidr.txt)
  telegramCidrs = [
    "91.105.192.0/23"
    "91.108.4.0/22"
    "91.108.8.0/22"
    "91.108.12.0/22"
    "91.108.16.0/22"
    "91.108.20.0/22"
    "91.108.56.0/22"
    "149.154.160.0/20"
    "185.76.151.0/24"
  ];
in {
  options.telegramWg = {
    enable = lib.mkEnableOption "Split-tunnel Telegram traffic through srvcon300 over WireGuard";
    wgAddress = lib.mkOption {
      type = lib.types.str;
      example = "10.100.0.5";
      description = "This host's address on the srvcon300 WireGuard net (/24).";
    };
    privateKeyFile = lib.mkOption {
      type = lib.types.str;
      description = "Path (e.g. sops secret) to this host's WireGuard private key.";
    };
    serverIpFile = lib.mkOption {
      type = lib.types.str;
      description = "Path (e.g. sops secret) holding srvcon300's public IP.";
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
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [pkgs.wireguard-tools];

    networking.wireguard.interfaces.wg0 = {
      ips = ["${cfg.wgAddress}/24"];
      privateKeyFile = cfg.privateKeyFile;
      peers = [
        {
          name = "srvcon300";
          publicKey = cfg.hubPublicKey;
          allowedIPs = ["10.100.0.0/24"] ++ telegramCidrs;
          persistentKeepalive = 25;
        }
      ];
    };

    systemd.services.telegram-wg-endpoint = {
      description = "Point wg0's srvcon300 peer at srvcon300's public IP (sops)";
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
  };
}
