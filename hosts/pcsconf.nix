{
  lib,
  config,
  inputs,
  pkgs,
  cpuvar,
  envir,
  desk,
  ...
}: let
  inherit (lib) getExe getExe' mkDefault optionalAttrs;
  # desktop/laptop-only parts (gaming, Hyprland session helpers, ...); the
  # builder mini PCs (desk = "builder", hosts/builderconf.nix) share the rest
  pc = desk != "builder";
in {
  imports = [
    inputs.earth-files.nixosModules.default
  ];
  # English/AU everywhere (i18n.defaultLocale = deflocale.locale), except:
  # 24-hour time (en_AU is 12-hour in Qt/KDE and Firefox, which use CLDR, not
  # glibc) and tenge for money. NixOS adds these to supportedLocales itself.
  i18n.extraLocaleSettings = {
    LC_TIME = "en_GB.UTF-8";
    LC_MONETARY = "kk_KZ.UTF-8";
  };
  boot = {
    plymouth.enable = true;
    kernelParams = [
      "quiet"
      "systemd.show_status=auto"
      "rd.udev.log_level=3"
      "rd.systemd.show_status=auto"
      "udev.log_level=3"
      "loglevel=3"
      "usbcore.autosuspend=-1"
      "plymouth.use-simpledrm"
      "fbcon=nodefer"
    ];
  };
  security = {
    polkit = {
      enable = true;
      enablePkexecWrapper = true;
    };
    rtkit.enable = true;
    chromiumSuidSandbox.enable = true;
  };
  programs =
    {
      traceroute.enable = true; # traceroute
      xwayland.enable = true; # xwayland for x11 apps
      # the only file manager and file picker (portal), on every PC
      earth-files = {
        enable = true;
        portal.enable = true;
      };
    }
    // optionalAttrs pc {
      coldlock.enable = true;
      steam = {
        enable = true;
        protontricks.enable = true;
        extest.enable = true;
      };
      gpu-screen-recorder.enable = true; # gpu screen recorder
      nm-applet.enable = true;
    };
  hardware = {
    enableAllFirmware = true;
    uinput.enable = true;
    cpu.${cpuvar.type}.updateMicrocode = mkDefault config.hardware.enableRedistributableFirmware;
    i2c.enable = true; # i2c devices support
  };
  xdg.portal = lib.mkIf pc {
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
    ];
    config = {
      common = {
        default = ["gtk"];
      };
      Hyprland = {
        default = ["hyprland" "gtk"];
        "org.freedesktop.impl.portal.FileChooser" = ["earthfiles"];
        "org.freedesktop.impl.portal.Settings" = ["gtk"];
        "org.freedesktop.impl.portal.Notification" = ["gtk"];
        "org.freedesktop.impl.portal.Inhibit" = ["gtk"];
        "org.freedesktop.impl.portal.Access" = ["gtk"];
      };
    };
  };

  services =
    {
      fstrim.enable = true; # trim for SSDs
      udev = {
        enable = true; # udev for hardware
        packages = lib.optionals pc [pkgs.game-devices-udev-rules];
      };

      printing.enable = true; # needed for printing and pdf export
      gvfs.enable = true; # Mount, trash, etc
      libinput.enable = true;
    }
    // optionalAttrs pc {
      scx-loader.config.default_sched = lib.mkForce null;
      gnome.sushi.enable = true; # file preview
    };
  environment = {
    variables.NIXOS_OZONE_WL = "1";
    etc."hypr/monitor-init.conf" = lib.mkIf pc {text = mkDefault '''';};
    systemPackages = with pkgs; [
      bash
      ntfs3g
      exfatprogs
      exfat

      polkit_gnome
      xhost
      vulkan-headers
      vulkan-tools
      vulkan-loader
      vulkan-validation-layers
      mesa

      libva-utils # vaapi test

      claude-code
      claude-desktop
      antigravity-cli
    ];
  };
  nix =
    {
      package = pkgs.nixVersions.latest;
    }
    // optionalAttrs pc {
      daemonCPUSchedPolicy = "idle";
      daemonIOSchedClass = "idle";
    };
  systemd = {
    settings.Manager = {
      DefaultTimeoutStopSec = "10s";
    };
    tmpfiles.rules = [
      "d /etc/backgrounds 0755 user users - -"
    ];
    user = lib.mkIf pc {
      slices.work = {
        description = "Low-priority work";
        sliceConfig.CPUWeight = "idle";
      };
      units."run-.scope" = {
        overrideStrategy = "asDropin";
        text = ''
          [Scope]
          CPUWeight=idle
        '';
      };
      services = {
        polkit-gnome-authentication-agent-1 = {
          description = "polkit-gnome-authentication-agent-1";
          wantedBy = ["graphical-session.target"];
          wants = ["graphical-session.target"];
          after = ["graphical-session.target"];
          serviceConfig = {
            Type = "simple";
            ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
            Restart = "on-failure";
            RestartSec = 1;
            TimeoutStopSec = 10;
          };
        };
      };
    };
  };
}
