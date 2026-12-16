{
  config,
  lib,
  pkgs,
  utils,
  ...
}: let
  # toptonf12 on the relay WireGuard net; Forgejo HTTP port from modules/forgejo.nix.
  forgejoUrl = "http://10.100.0.3:3000";

  # nix-host CI runners with native Nix daemon access. The Forgejo server lives on
  # toptonf12 (modules/forgejo.nix); they reach it over the WireGuard relay net,
  # the only interface it listens on. Each stays cleanly inactive until its own
  # runner UUID + token are provisioned in <credsDir>/{uuid,token}.
  runners = {
    nuc10ch = {
      credsDir = "/var/lib/forgejo-runner-creds";
      labels = ["nix-host:host" "linux-x86_64:host" "vulkan-amd:host"];
      hostPackages = with pkgs; [vulkan-tools wayland-utils];
      groups = ["video" "render"]; # /dev/dri
    };
    # Separate instance so phone jobs do not queue behind GPU jobs.
    nuc10ch-phones = {
      credsDir = "/var/lib/forgejo-runner-creds-phones";
      labels = ["aarch64-mobile:host" "turnip-tbdr:host" "android-hil:host"];
      hostPackages = [pkgs.android-tools];
      groups = ["users"]; # USB access to cheetah (udev rule in hosts/nuc10ch)
    };
  };
in {
  services.forgejo-runner.instances =
    lib.mapAttrs (_: r: {
      enable = true;
      settings = {
        log.level = "info";
        cache.enabled = true;
        runner = {
          capacity = 1;
          inherit (r) labels;
        };
        server.connections.default = {
          url = forgejoUrl;
          uuid = "@UUID@";
        };
      };
      secrets.server.connections.default.token_url = "${r.credsDir}/token";
      hostPackages = with pkgs;
        [
          bash
          coreutils
          curl
          diffutils
          findutils
          gawk
          git
          git-lfs
          gnugrep
          gnused
          gnutar
          gzip
          jq
          nodejs
          openssh
          wget
          xz
          zstd
          config.nix.package
        ]
        ++ r.hostPackages;
    })
    runners;

  systemd.tmpfiles.rules = lib.mapAttrsToList (_: r: "d ${r.credsDir} 0700 root root -") runners;

  systemd.services = lib.mapAttrs' (name: r:
    lib.nameValuePair "forgejo-runner-${utils.escapeSystemdPath name}" {
      after = ["network-online.target" "wireguard-wg0.service"];
      wants = ["network-online.target"];
      unitConfig.ConditionPathExists = [
        "${r.credsDir}/uuid"
        "${r.credsDir}/token"
      ];
      environment = {
        NIX_REMOTE = "daemon";
      };
      preStart = ''
        uuid=$(${pkgs.coreutils}/bin/tr -d '[:space:]' < "$CREDENTIALS_DIRECTORY/UUID")
        cp -f ${config.services.forgejo-runner.instances.${name}.configFile} ./config.yaml
        chmod u+w ./config.yaml
        ${pkgs.gnused}/bin/sed -i "s/@UUID@/$uuid/g" ./config.yaml
        chmod u-w ./config.yaml
      '';
      serviceConfig = {
        ExecStart = lib.mkForce "${lib.getExe config.services.forgejo-runner.package} daemon --config ./config.yaml";
        LoadCredential = ["UUID:${r.credsDir}/uuid"];
        SupplementaryGroups = r.groups;
      };
    })
  runners;
}
