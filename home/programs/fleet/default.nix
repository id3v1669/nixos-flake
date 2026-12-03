{
  config,
  pkgs,
  ...
}: let
  fleet = pkgs.writeShellApplication {
    name = "fleet";
    runtimeInputs = with pkgs; [git nix openssh rsync coreutils gawk gnugrep jq];
    excludeShellChecks = ["SC2029" "SC2016"];
    text = ''
      export FLEET_REPO=''${FLEET_REPO:-${config.home.homeDirectory}/myrepos/nixos-flake}
      export FLEET_SIGN_KEY=''${FLEET_SIGN_KEY:-${config.sops.secrets.fleet-sign-key.path}}
      export FLEET_SSH_SIGN_KEY=''${FLEET_SSH_SIGN_KEY:-${config.sops.secrets.fleet-builder-key.path}}
      ${builtins.readFile ./fleet.sh}
    '';
  };
in {
  home.packages = [fleet];
  sops.secrets.fleet-builder-key = {
    sopsFile = ./../../../secrets/user/fleet.enc.yaml;
    key = "builder_ssh_key";
    path = "${config.home.homeDirectory}/.ssh/fleet-builder";
  };
  sops.secrets.fleet-sign-key = {
    sopsFile = ./../../../secrets/user/fleet.enc.yaml;
    key = "sign_key";
  };
}
