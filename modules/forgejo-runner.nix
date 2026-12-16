{
  config,
  lib,
  pkgs,
  ...
}: let
  # toptonf12 on the relay WireGuard net; Forgejo HTTP port from modules/forgejo.nix.
  forgejoUrl = "http://10.100.0.3:3000";
  runnerCredsDir = "/var/lib/forgejo-runner-creds";
in {
  # nix-host CI runner with native Nix daemon + /dev/dri Vulkan GPU access.
  # The Forgejo server lives on toptonf12 (modules/forgejo.nix); this runner
  # reaches it over the WireGuard relay net, the only interface it listens on.
  # Stays cleanly inactive until runner UUID + token are provisioned in
  # /var/lib/forgejo-runner-creds/{uuid,token}.
  services.forgejo-runner.instances.nuc10ch = {
    enable = true;
    settings = {
      log.level = "info";
      cache.enabled = true;
      runner = {
        capacity = 1;
        labels = [
          "nix-host:host"
        ];
      };
      server.connections.default = {
        url = forgejoUrl;
        uuid = "@UUID@";
      };
    };
    secrets.server.connections.default.token_url = "${runnerCredsDir}/token";
    hostPackages = with pkgs; [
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
      vulkan-tools
      wayland-utils
      wget
      xz
      zstd
      config.nix.package
    ];
  };

  systemd.tmpfiles.rules = [
    "d ${runnerCredsDir} 0700 root root -"
  ];

  systemd.services.forgejo-runner-nuc10ch = {
    after = ["network-online.target" "wireguard-wg0.service"];
    wants = ["network-online.target"];
    unitConfig.ConditionPathExists = [
      "${runnerCredsDir}/uuid"
      "${runnerCredsDir}/token"
    ];
    environment = {
      NIX_REMOTE = "daemon";
    };
    preStart = ''
      uuid=$(${pkgs.coreutils}/bin/tr -d '[:space:]' < "$CREDENTIALS_DIRECTORY/UUID")
      cp -f ${config.services.forgejo-runner.instances.nuc10ch.configFile} ./config.yaml
      chmod u+w ./config.yaml
      ${pkgs.gnused}/bin/sed -i "s/@UUID@/$uuid/g" ./config.yaml
      chmod u-w ./config.yaml
    '';
    serviceConfig = {
      ExecStart = lib.mkForce "${lib.getExe config.services.forgejo-runner.package} daemon --config ./config.yaml";
      LoadCredential = ["UUID:${runnerCredsDir}/uuid"];
      SupplementaryGroups = ["video" "render"];
    };
  };
}
