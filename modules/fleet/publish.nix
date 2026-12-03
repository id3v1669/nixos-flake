{
  config,
  pkgs,
  uservars,
  ...
}: {
  sops.secrets.fleet-sign-key = {
    sopsFile = ./../../secrets/toptonf12/fleet.enc.yaml;
    key = "sign_key";
  };
  systemd.services.fleet-publish = {
    description = "Weekly fleet bump: build both boxes, publish all or nothing";
    restartIfChanged = false;
    unitConfig.X-StopOnRemoval = false;
    after = ["network-online.target"];
    wants = ["network-online.target"];
    path = with pkgs; [git nix util-linux coreutils jq openssh claude-desktop-update "/run/current-system/sw"];
    environment = {
      FLEET_REPO = "/home/${uservars.name}/myrepos/nixos-flake";
      FLEET_USER = uservars.name;
      FLEET_SIGN_KEY = config.sops.secrets.fleet-sign-key.path;
      FLEET_SSH_SIGN_KEY = config.sops.secrets.fleet-builder-key.path;
    };
    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "6h";
    };
    script = builtins.readFile ./publish.sh;
  };
  systemd.timers.fleet-publish = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "Sun 04:00";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };
}
