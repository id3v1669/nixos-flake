{
  pkgs,
  uservars,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./../configuration.nix
    ./../pcsconf.nix
    ./../builderconf.nix
    ./../../modules/gpu.nix
    ./../../modules/greeters/sddm.nix
    ./../../modules/fleet/builder.nix
    ./../../modules/fleet/builder-sign.nix
    # Enable after the forgejo-backup disk scan is done (about 2026-12-18): a false
    # watchdog trip would reboot the box and restart the two-day scan.
    # ./../../modules/fleet/watchdog.nix
    ./../../modules/fleet/pull.nix
    ./../../modules/forgejo-runner.nix
    ./../../modules/bluetooth.nix
    ./../../modules/fonts.nix
    ./../../modules/relay-client.nix
    ./../../modules/rustdesk.nix
    ./../../modules/security.nix
    ./../../modules/sound.nix
    ./../../modules/sudo.nix
    ./../../modules/swhkdp.nix
    ./../../modules/virtualisation.nix
  ];

  relayClient.wgAddress = "10.100.0.4";

  hardware.amdgpu.opencl.enable = true;
  services.xserver.videoDrivers = ["amdgpu" "radeon"];

  hardware.display = {
    edid.modelines."virt1080p" = "173.00 1920 2048 2248 2576 1080 1083 1088 1120 -hsync +vsync";
    outputs."HDMI-A-2" = {
      edid = "virt1080p.bin";
      mode = "e";
    };
  };

  networking.networkmanager.ensureProfiles.profiles.perseus-usb = {
    connection = {
      id = "perseus-usb";
      type = "ethernet";
      autoconnect = true;
    };
    ethernet = {
      mac-address = "02:70:65:72:73:02";
    };
    ipv4 = {
      method = "manual";
      address1 = "172.16.42.2/24";
      never-default = true;
    };
    ipv6.method = "disabled";
  };

  programs.ssh = {
    knownHosts.perseus = {
      hostNames = ["172.16.42.1" "perseus"];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFzjIAJu9tKHivRxblO26l3yVjuje0+uepsWpHJcJCaa";
    };
    extraConfig = ''
      Host perseus 172.16.42.1
        HostName 172.16.42.1
        User root
        IdentityFile ~/.ssh/nuc-github
        IdentitiesOnly yes
        ConnectTimeout 5
    '';
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0660", GROUP="users", TAG+="uaccess"
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", ATTR{idProduct}=="4ee7", ATTR{serial}=="2B041FDH300M9G", TAG+="systemd", ENV{SYSTEMD_WANTS}+="cheetah-charge-cap.service"
  '';

  systemd.services.cheetah-charge-cap = {
    description = "Apply 70-80% hardware charge cap to Pixel 7 Pro (cheetah)";
    path = [pkgs.android-tools];
    serviceConfig = {
      Type = "oneshot";
      User = uservars.name;
      Group = "users";
      Environment = "HOME=/home/${uservars.name}";
      TimeoutStartSec = "30s";
      KillMode = "process";
    };
    script = ''
      serial=2B041FDH300M9G
      adb -s "$serial" wait-for-device
      if [ "$(adb -s "$serial" shell id -u | tr -d '\r')" != "0" ]; then
        adb -s "$serial" root
        adb -s "$serial" wait-for-device
      fi
      adb -s "$serial" shell 'echo 70 > /sys/devices/platform/google,charger/charge_start_level && echo 80 > /sys/devices/platform/google,charger/charge_stop_level'
    '';
  };

  environment.systemPackages = [
    pkgs.usbutils
    pkgs.android-tools
  ];
}
