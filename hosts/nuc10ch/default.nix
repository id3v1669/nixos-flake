{...}: {
  imports = [
    ./hardware-configuration.nix
    ./../configuration.nix
    ./../pcsconf.nix
    ./../builderconf.nix
    ./../../modules/gpu.nix
    ./../../modules/greeters/sddm.nix
    ./../../modules/fleet/builder.nix
    ./../../modules/fleet/pull.nix
    ./../../modules/forgejo.nix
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
}
