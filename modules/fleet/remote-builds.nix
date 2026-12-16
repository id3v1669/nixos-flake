{
  config,
  lib,
  hostname,
  uservars,
  ...
}: let
  keys = import ./keys.nix;
  uses = {
    msigf66 = ["toptonf12" "nuc10ch"];
    toptonf12 = ["nuc10ch"];
  };
  machines = uses.${hostname};
  capacity = {
    toptonf12 = {
      maxJobs = 4;
      speedFactor = 2;
    };
    nuc10ch = {
      maxJobs = 2;
      speedFactor = 1;
    };
  };
  topton = hostname == "toptonf12";
  sshKey =
    if topton
    then config.sops.secrets.fleet-builder-key.path
    else "/home/${uservars.name}/.ssh/fleet-builder";
in {
  sops.secrets = lib.mkIf topton {
    fleet-builder-key = {
      sopsFile = ./../../secrets/toptonf12/fleet.enc.yaml;
      key = "builder_ssh_key";
    };
  };
  nix.distributedBuilds = true;
  nix.settings.builders-use-substitutes = true;
  nix.settings.extra-substituters = lib.mkIf (!topton) ["http://toptonf12:${toString keys.cachePort}"];
  nix.settings.extra-trusted-public-keys =
    lib.mkIf (!topton)
    (lib.attrValues keys.publisherKeys ++ lib.optional (keys.ciCacheKey != null) keys.ciCacheKey);
  nix.settings.connect-timeout = lib.mkIf (!topton) 3;
  nix.buildMachines = map (h:
    {
      hostName = h;
      sshUser = "nixbuilder";
      protocol = "ssh-ng";
      system = "x86_64-linux";
      inherit sshKey;
      supportedFeatures = ["nixos-test" "benchmark" "big-parallel" "kvm"];
    }
    // capacity.${h})
  machines;
  programs.ssh.knownHosts = lib.genAttrs machines (h: {
    hostNames = [h];
    publicKey = keys.hostKeys.${h};
  });
  programs.ssh.extraConfig = ''
    Host ${lib.concatStringsSep " " machines}
      ConnectTimeout 5
  '';
}
