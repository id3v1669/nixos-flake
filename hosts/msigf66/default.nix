{
  uservars,
  config,
  pkgs,
  stable,
  inputs,
  lib,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./../configuration.nix
    ./../pcsconf.nix
    ./../../modules/auto-cpufreq.nix
    ./../../modules/virtualisation.nix
    ./../../modules/fonts.nix
    ./../../modules/sound.nix
    ./../../modules/gpu.nix
    ./../../modules/security.nix
    ./../../modules/sudo.nix
    ./../../modules/swhkdp.nix
    ./../../modules/game-isolate.nix
    ./../../modules/bluetooth.nix
    ./../../modules/greeters/sddm.nix
    ./../../modules/fleet/remote-builds.nix
    ./../../modules/telegram-wg.nix
  ];
  sops = {
    defaultSopsFormat = "yaml";
    age.sshKeyPaths = ["/home/${uservars.name}/.ssh/master"];
    secrets = {
      srvcon300_ip.sopsFile = ./../../secrets/user/ssh-hosts.enc.yaml;
      wg_private.sopsFile = ./../../secrets/user/wg-msigf66.enc.yaml;
    };
  };
  telegramWg = {
    enable = true;
    wgAddress = "10.100.0.5";
    privateKeyFile = config.sops.secrets.wg_private.path;
    serverIpFile = config.sops.secrets.srvcon300_ip.path;
  };
  services.gameIsolate = {
    enable = true;
    gameCpus = "4-9";
    otherCpus = "0-3,10-19";
  };
  networking = {
    firewall.enable = false;
    enableIPv6 = false;
    networkmanager.ensureProfiles.profiles.minipc-direct = {
      connection = {
        id = "minipc-direct";
        type = "ethernet";
        interface-name = "enp5s0";
        autoconnect = true;
        autoconnect-priority = 100;
      };
      ipv4 = {
        method = "shared";
        never-default = true;
      };
      ipv6.method = "disabled";
    };
  };
  programs = {
    gamemode = {
      enable = true;
      settings = {
        general = {
          reaper_freq = 5;
          desiredgov = "performance";
          softrealtime = "auto";
          ioprio = 0;
        };
        cpu = {
          park_cores = "no";
          pin_cores = "no";
        };
        custom = {
          start = "${pkgs.libnotify}/bin/notify-send 'GameMode started'";
          end = "${pkgs.libnotify}/bin/notify-send 'GameMode ended'";
          script_timeout = 10;
        };
      };
    };
  };
  users.users.${uservars.name} = {
    linger = true;
    extraGroups = [
      "gamemode"
      "wheel"
      "networkmanager"
      "rustdesk"
      "input"
      "disk"
      "i2c"
      "veracrypt"
      "usbmux"
    ];
  };
  services.ddccontrol.enable = true;
  systemd.services.surrealdb.serviceConfig.ProcSubset = lib.mkForce "all";
  systemd.services.surrealdb.environment.SURREAL_BUCKET_FOLDER_ALLOWLIST = "/var/lib/surrealdb/buckets";
  systemd.services.surrealdb.serviceConfig.StateDirectory = [
    "surrealdb"
    "surrealdb/buckets"
  ];
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    settings.port = 5432;
    authentication = lib.mkBefore ''
      host all all 127.0.0.1/32 trust
      host all all ::1/128      trust
    '';
    ensureDatabases = ["devdb"];
    ensureUsers = [
      {
        name = uservars.name;
        ensureClauses = {
          login = true;
          superuser = true;
          createdb = true;
          createrole = true;
        };
      }
    ];
  };
  services = {
    surrealdb = {
      enable = true;
      package = pkgs.surrealdbx;
      dbPath = "surrealkv:///var/lib/surrealdb";
      port = 8000;
      extraFlags = ["--allow-all" "--user" "root" "--pass" "root" "--allow-experimental" "files"];
    };
    auto-cpufreq.settings = {
      charger = {
        governor = "performance";
      };
    };
  };
  environment.systemPackages = with pkgs; [
    lutris
    uv
    awscli2
    obsidian
    camunda-modeler
    apfs-fuse
    fuse
    android-tools
    rustdesk-flutter # works with wayland
    #surrealistx
    dbeaver-bin
    wlrctl
    wtype
    proton-vpn
    #opencode
    graphify
  ];
  nix.settings = {
    auto-optimise-store = true;
    max-jobs = 2;
    cores = 5;
    keep-derivations = true;
    keep-outputs = true;
  };
  systemd.services.nix-daemon.serviceConfig.AllowedCPUs = "0-9";
  nixpkgs.overlays = let
    cFlags = ["-O3" "-pipe" "-march=alderlake" "-mtune=alderlake"];

    optimizeC = pkg:
      pkg.overrideAttrs (old: {
        env =
          (old.env or {})
          // {
            NIX_CFLAGS_COMPILE = (old.env.NIX_CFLAGS_COMPILE or "") + " " + toString cFlags;
          };
      });
  in [
    (final: prev: {
      #hyprland = optimizeC prev.hyprland;
      #mesa = optimizeC prev.mesa;
    })
  ];
}
