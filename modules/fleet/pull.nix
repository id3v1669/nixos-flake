{
  lib,
  pkgs,
  hostname,
  ...
}: let
  keys = import ./keys.nix;
  port = toString keys.cachePort;
  health = pkgs.writeShellApplication {
    name = "fleet-health";
    runtimeInputs = with pkgs; [openssh iproute2 systemd wireguard-tools gawk gnugrep coreutils];
    text = builtins.readFile ./health.sh;
  };
  # the Topton pulls from itself; the NUC tries the LAN name, then WireGuard
  caches =
    if hostname == "toptonf12"
    then "http://127.0.0.1:${port}"
    else "http://toptonf12:${port} http://10.100.0.3:${port}";
  env = {
    FLEET_HOST = hostname;
    FLEET_CACHES = caches;
    FLEET_HEALTH = lib.getExe health;
  };
  tools = with pkgs; [nix curl jq iproute2 systemd coreutils gnugrep];
in {
  boot.loader.systemd-boot.bootCounting = {
    enable = true;
    tries = 3;
  };
  nix.settings.extra-trusted-public-keys = lib.attrValues keys.publisherKeys;
  environment.systemPackages = [health];
  systemd.tmpfiles.rules = ["d /var/lib/fleet-pull 0755 root root -"];

  systemd.services.fleet-pull = {
    description = "Pull and apply this box's fleet target";
    restartIfChanged = false;
    unitConfig.X-StopOnRemoval = false;
    after = ["network-online.target"];
    wants = ["network-online.target"];
    path = tools ++ [pkgs.openssh];
    environment = env // {FLEET_ALLOWED_SIGNERS = "${import ./allowed-signers.nix pkgs}";};
    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "2h";
    };
    script = builtins.readFile ./pull.sh;
  };
  systemd.timers.fleet-pull = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "15min";
      OnUnitActiveSec = "30min";
    };
  };

  systemd.services.fleet-verify = {
    description = "Verify a staged fleet update, or restore the good system";
    restartIfChanged = false;
    before = ["boot-complete.target"];
    requiredBy = ["boot-complete.target"];
    wantedBy = ["multi-user.target"];
    after = ["network-online.target"];
    wants = ["network-online.target"];
    path = tools;
    environment = env;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "600";
    };
    script = builtins.readFile ./verify.sh;
  };
}
