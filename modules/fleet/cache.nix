{
  config,
  lib,
  pkgs,
  uservars,
  ...
}: let
  keys = import ./keys.nix;
  fleet-accept = pkgs.writeShellApplication {
    name = "fleet-accept";
    runtimeInputs = with pkgs; [jq rsync git util-linux coreutils openssh];
    text = ''
      export FLEET_REPO=''${FLEET_REPO:-/home/${uservars.name}/myrepos/nixos-flake}
      export FLEET_ALLOWED_SIGNERS=${import ./allowed-signers.nix pkgs}
      ${builtins.readFile ./accept.sh}
    '';
  };
in {
  services.harmonia.cache = {
    enable = true;
    settings.bind = "127.0.0.1:5000";
    # adds to the signatures already on a path, so fleet signatures survive
    signKeyPaths = lib.mkIf (keys.ciCacheKey != null) [config.sops.secrets.ci-cache-key.path];
  };
  sops.secrets = lib.mkIf (keys.ciCacheKey != null) {
    ci-cache-key = {
      sopsFile = ./../../secrets/toptonf12/fleet.enc.yaml;
      key = "ci_cache_key";
    };
  };

  services.nginx = {
    enable = true;
    virtualHosts.fleet = {
      listen = [
        {
          addr = "0.0.0.0";
          port = keys.cachePort;
        }
      ];
      locations."= /targets.json" = {
        alias = "/var/lib/fleet/www/targets.json";
        extraConfig = "add_header Cache-Control no-store;";
      };
      locations."/".proxyPass = "http://127.0.0.1:5000";
      extraConfig = ''
        allow 127.0.0.1;
        allow ::1;
        allow 192.168.50.0/24;
        allow 10.100.0.0/24;
        deny all;
      '';
    };
  };
  networking.firewall.allowedTCPPorts = [keys.cachePort];

  users.groups.fleet = {};
  users.users.${uservars.name}.extraGroups = ["fleet"];
  systemd.tmpfiles.rules = [
    "d /var/lib/fleet 2775 root fleet -"
    "d /var/lib/fleet/www 2775 root fleet -"
    "d /nix/var/nix/gcroots/fleet 2775 root fleet -"
    "f /var/lib/fleet/publish.lock 0664 root fleet -"
  ];
  environment.systemPackages = [fleet-accept];
}
