{
  lib,
  config,
  pkgs,
  cpuvar,
  gpuvar,
  uservars,
  ...
}: {
  hardware =
    {
      graphics = {
        enable = true;
        enable32Bit = gpuvar.type != "Adreno";
        extraPackages =
          (with pkgs; [
            libva
            libva-vdpau-driver
            libvdpau-va-gl
          ])
          ++ lib.lists.optionals (gpuvar.type == "nvidia" && gpuvar.tech != "nvk") (with pkgs; [
            nvidia-vaapi-driver
          ])
          ++ lib.lists.optionals (gpuvar.type == "intel" || (cpuvar.type == "intel" && cpuvar.hasIntegrated && !cpuvar.integratedBroken)) (with pkgs; [
            intel-media-driver
            vaapi-intel-hybrid
            intel-vaapi-driver
          ])
          ++ lib.lists.optionals (gpuvar.type == "amd" || (cpuvar.type == "amd" && cpuvar.hasIntegrated && !cpuvar.integratedBroken)) (with pkgs; [
            ]);
        extraPackages32 =
          (with pkgs.pkgsi686Linux; [
            libva-vdpau-driver
            libvdpau-va-gl
          ])
          ++ lib.lists.optionals (gpuvar.type == "nvidia" && gpuvar.tech != "nvk") (with pkgs.pkgsi686Linux; [
            nvidia-vaapi-driver
          ])
          ++ lib.lists.optionals (gpuvar.type == "intel" || (cpuvar.type == "intel" && cpuvar.hasIntegrated && !cpuvar.integratedBroken)) (with pkgs.pkgsi686Linux; [
            intel-media-driver
            vaapi-intel-hybrid
            intel-vaapi-driver
          ])
          ++ lib.lists.optionals (gpuvar.type == "amd" || (cpuvar.type == "amd" && cpuvar.hasIntegrated && !cpuvar.integratedBroken)) (with pkgs; [
            ]);
      };
    }
    // lib.optionalAttrs (gpuvar.type == "nvidia" && gpuvar.tech != "nvk") {
      nvidia =
        {
          open = true;
          nvidiaSettings = false;
          modesetting.enable = true;
          powerManagement.enable = true;
          forceFullCompositionPipeline = true;
          branch = "latest";
        }
        // lib.optionalAttrs (gpuvar.tech == "sync" || gpuvar.tech == "offload") {
          prime =
            {
              sync.enable = gpuvar.tech == "sync";
              offload.enable = gpuvar.tech == "offload";
              nvidiaBusId = "${gpuvar.busd}";
            }
            // lib.optionalAttrs (cpuvar.type == "intel") {
              intelBusId = "${gpuvar.busi}";
            }
            // lib.optionalAttrs (cpuvar.type == "amd") {
              amdBusId = "${gpuvar.busi}";
            };
        };
    };
  services.xserver.videoDrivers =
    lib.lists.optionals (gpuvar.type == "intel") [
      "intel"
    ]
    ++ lib.lists.optionals (gpuvar.type == "nvidia" && gpuvar.tech != "nvk") [
      "nvidia"
    ]
    ++ lib.lists.optionals (gpuvar.type == "amd" || (cpuvar.type == "amd" && cpuvar.hasIntegrated)) ["amdgpu" "radeon"];
  environment = {
    systemPackages =
      [
        pkgs.ffmpeg-full
      ]
      ++ lib.lists.optionals (gpuvar.type == "nvidia" && gpuvar.tech != "nvk") (with pkgs; [
        egl-wayland
        nvidia-system-monitor-qt
      ]);
    variables =
      {
      }
      // lib.optionalAttrs (gpuvar.type == "nvidia" && gpuvar.tech == "native") {
        LIBVA_DRIVER_NAME = "nvidia";
        GBM_BACKEND = "nvidia-drm";
        __GLX_VENDOR_LIBRARY_NAME = "nvidia";
        NVD_BACKEND = "direct";
        NVD_ENABLE_NVENC = "1";
        __GL_GSYNC_ALLOWED = "1";
        __GL_VRR_ALLOWED = "1";
      };
  };
  users.users.${uservars.name}.extraGroups = ["video"];
}
