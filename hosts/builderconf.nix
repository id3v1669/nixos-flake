{
  config,
  lib,
  pkgs,
  uservars,
  hostname,
  ...
}: {
  networking.hostName = lib.mkForce hostname;
  system.replaceDependencies.replacements = lib.mkForce [];
  sops = {
    defaultSopsFormat = "yaml";
    age.sshKeyPaths = ["/home/${uservars.name}/.ssh/nuc-github"];
    secrets.srvcon300_ip = {
      sopsFile = ./../secrets + "/${hostname}/net.enc.yaml";
    };
  };

  relayClient = {
    enable = true;
    name = hostname;
    serverIpFile = config.sops.secrets.srvcon300_ip.path;
  };

  networking.firewall.enable = true;

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  programs = {
    ssh.knownHosts.github.hostNames = ["ssh.github.com" "[ssh.github.com]:443"];
    direnv.loadInNixShell = lib.mkForce false;
  };

  users.users.${uservars.name} = {
    extraGroups = [
      "wheel"
      "networkmanager"
      "input"
      "uinput" # sunshine virtual input devices
      "disk"
      "i2c"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILRrL2yHDWPbnnpMTKGJ7Ww8LIHHCveyUg1EXq877hGf user@l14g3Hyprland"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFHYz/AMGXYbzDhRkiUG/vmXAY5i5su3qKaP87yFATtn git@id3v1669.com"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINCup+ZySdJ4h+tupuERhuK148BHcrbPGm3zL5GWuKCs git@id3v1669.com"
    ];
  };

  nix.settings.trusted-users = ["${uservars.name}"];

  environment.systemPackages = with pkgs; [
    uv
    awscli2
    gh
    onefetch
    p7zip
    asar
    file
    obsidian
    vlc
    wayland-utils
    wl-clipboard
  ];

  systemd.oomd.enable = false;
}
