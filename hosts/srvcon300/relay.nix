{
  config,
  lib,
  pkgs,
  uservars,
  ...
}: let
  relaySops = ./../../secrets/system/srvcon300-relay.enc.yaml;
  registryPort = 8473;
  peers = {
    toptonf12 = "10.100.0.3";
    nuc10ch = "10.100.0.4";
  };
  minipcKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINCup+ZySdJ4h+tupuERhuK148BHcrbPGm3zL5GWuKCs git@id3v1669.com";
  lanregRead = pkgs.writeShellScript "lanreg-read" ''
    case "''${SSH_ORIGINAL_COMMAND:-}" in
    ${lib.concatMapStringsSep "|" (n: "\"cat /var/lib/lanreg/${n}\"") (lib.attrNames peers)})
      exec ${pkgs.coreutils}/bin/cat "''${SSH_ORIGINAL_COMMAND#cat }" ;;
    *) echo "lanreg-read: command not allowed" >&2; exit 1 ;;
    esac
  '';
  minipcOpts = lib.concatStringsSep "," (
    ["restrict" "port-forwarding"]
    ++ map (ip: ''permitopen="${ip}:22"'') (lib.attrValues peers)
    ++ [''permitlisten="localhost:1"'' ''command="${lanregRead}"'']
  );
  rustdeskKeys = pkgs.writeShellScript "rustdesk-install-keys" ''
    install -m 600 -o rustdesk -g rustdesk ${config.sops.secrets.hbbs_private.path} /var/lib/rustdesk/id_ed25519
    install -m 644 -o rustdesk -g rustdesk ${config.sops.secrets.hbbs_public.path} /var/lib/rustdesk/id_ed25519.pub
  '';
in {
  sops.secrets = {
    wg_private.sopsFile = relaySops;
    hbbs_private.sopsFile = relaySops;
    hbbs_public.sopsFile = relaySops;
  };

  networking.firewall.trustedInterfaces = ["wg0"];
  networking.nat = {
    enable = true;
    externalInterface = "eth0";
    internalInterfaces = ["wg0"];
  };
  networking.wireguard.interfaces.wg0 = {
    ips = ["10.100.0.1/24"];
    listenPort = 51820;
    privateKeyFile = config.sops.secrets.wg_private.path;
    peers = [
      {
        name = "phone";
        publicKey = "cmevZuH/wI10atM25ptaCxirNulb/oygP/b3AaeD6xg=";
        allowedIPs = ["10.100.0.2/32"];
      }
      {
        name = "toptonf12";
        publicKey = "TDkFHso6IRfWqLgSEEmB3DlwxEX+WZzhoX6YCEhCaUo=";
        allowedIPs = ["10.100.0.3/32"];
      }
      {
        name = "nuc10ch";
        publicKey = "tdH3D40Hg2iFGiSDICH+Ns9gcmMfdqj2KVc6Ptu3LCw=";
        allowedIPs = ["10.100.0.4/32"];
      }
      {
        name = "msigf66";
        publicKey = "Uil2L5vB+Gy7GKd2dXizDWGO0V8zssiRGd4BWkiqQGQ=";
        allowedIPs = ["10.100.0.5/32"];
      }
    ];
  };

  users.users.${uservars.name}.openssh.authorizedKeys.keys = ["${minipcOpts} ${minipcKey}"];

  users.users.lanreg = {
    isSystemUser = true;
    group = "lanreg";
  };
  users.groups.lanreg = {};
  systemd.services.lanreg = {
    description = "LAN-IP registry for the relay mini PCs (wg0 only)";
    wantedBy = ["multi-user.target"];
    after = ["network.target" "wireguard-wg0.service"];
    environment = {
      LANREG_DIR = "/var/lib/lanreg";
      LANREG_PORT = toString registryPort;
      LANREG_PEERS = builtins.toJSON peers;
    };
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 -I ${./lanreg.py}";
      User = "lanreg";
      Group = "lanreg";
      StateDirectory = "lanreg";
      StateDirectoryMode = "0755";
      UMask = "0022";
      Restart = "always";
      RestartSec = 5;
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectKernelTunables = true;
      ProtectControlGroups = true;
      RestrictAddressFamilies = ["AF_INET" "AF_INET6"];
    };
  };

  services.rustdesk-server = {
    enable = true;
    openFirewall = false;
  };
  systemd.services.rustdesk-signal.serviceConfig = {
    ExecStartPre = ["+${rustdeskKeys}"];
    ExecStart = lib.mkForce "${config.services.rustdesk-server.package}/bin/hbbs -k _";
  };
  systemd.services.rustdesk-relay.serviceConfig = {
    ExecStartPre = ["+${rustdeskKeys}"];
    ExecStart = lib.mkForce "${config.services.rustdesk-server.package}/bin/hbbr -k _";
  };
}
