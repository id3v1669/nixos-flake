{...}: {
  imports = [
    ./hardware-configuration.nix
    ./../configuration.nix
    ./../pcsconf.nix
    ./../builderconf.nix
    ./../../modules/gpu.nix
    ./../../modules/greeters/sddm.nix
    ./../../modules/fleet/builder.nix
    ./../../modules/fleet/cache.nix
    ./../../modules/fleet/ci-push.nix
    ./../../modules/fleet/hub-caps.nix
    ./../../modules/fleet/publish.nix
    ./../../modules/fleet/pull.nix
    ./../../modules/fleet/remote-builds.nix
    ./../../modules/forgejo.nix
    ./../../modules/bluetooth.nix
    ./../../modules/fonts.nix
    ./../../modules/relay-client.nix
    ./../../modules/rustdesk.nix
    ./../../modules/security.nix
    ./../../modules/sound.nix
    ./../../modules/sudo.nix
    ./../../modules/swhkdp.nix
    ./../../modules/topton-fan
    ./../../modules/virtualisation.nix
  ];

  relayClient.wgAddress = "10.100.0.3";
  services.xserver.videoDrivers = ["modesetting"];

  hardware.display = {
    edid.modelines."virt1080prb" = "138.50 1920 1968 2000 2080 1080 1083 1088 1111 +hsync -vsync";
    outputs."HDMI-A-2" = {
      edid = "virt1080prb.bin";
      mode = "e";
    };
  };
  boot.initrd.extraFirmwarePaths = ["edid/virt1080prb.bin"];
}
