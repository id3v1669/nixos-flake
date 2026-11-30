{
  pkgs,
  lib,
  desk,
  uservars,
  ...
}: let
  builder = desk == "builder";
in {
  services = {
    desktopManager.plasma6.enable = true;
    displayManager.defaultSession = "plasma";
  };

  environment = {
    systemPackages = with pkgs.kdePackages; [
      kclock
      ksystemlog
      partitionmanager
    ];
    plasma6.excludePackages = with pkgs.kdePackages; [
      kcolorchooser # Color picker
      sddm-kcm # SDDM configuration module
      isoimagewriter
      kcharselect
      kcalc
      elisa # Music player
      khelpcenter
      kate
      okular
      qrca
      kdepim-runtime # Akonadi agents
      kmahjongg
      kmines
      konversation # IRC client
      kpat # Solitaire
      ksudoku
      ktorrent
      discover # Software center for Flatpaks/firmware updates
      kolourpaint
      dolphin # banned: earth-files is the file manager
      dolphin-plugins # would pull dolphin back in
    ];

    etc = {
      "xdg/kwalletrc".text = ''
        [Wallet][$i]
        Enabled=false
        First Use=false
      '';
      "xdg/autostart/pam_kwallet_init.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=pam_kwallet_init
        Hidden=true
      '';
    };
  };

  security.pam.services = {
    login.kwallet.enable = lib.mkForce false;
    kde.kwallet.enable = lib.mkForce false;
  };

  systemd.user.services.plasma-kwallet-pam.enable = false;
  systemd.user.services.plasma-polkit-agent.enable = false;

  xdg.portal.config.kde = {
    default = "kde";
    "org.freedesktop.impl.portal.Settings" = ["kde" "gtk"];
    "org.freedesktop.impl.portal.Secret" = "none";
    "org.freedesktop.impl.portal.Notification" = "plasmanotify";
    "org.freedesktop.impl.portal.FileChooser" = ["earthfiles"];
  };

  systemd.sleep.settings.Sleep = {
    AllowSuspend = "no";
    AllowHibernation = "no";
    AllowHybridSleep = "no";
    AllowSuspendThenHibernate = "no";
  };
  systemd.targets = lib.genAttrs ["sleep" "suspend" "hibernate" "hybrid-sleep" "suspend-then-hibernate"] (_: {
    enable = false;
  });

  environment.sessionVariables = lib.mkIf builder {
    KWIN_USE_OVERLAYS = "0";
    KWIN_DRM_NO_DIRECT_SCANOUT = "1";
  };

  services.displayManager.autoLogin = lib.mkIf builder {
    enable = true;
    user = uservars.name;
  };
  environment.etc."xdg/kscreenlockerrc" = lib.mkIf builder {
    text = ''
      [Daemon][$i]
      Autolock=false
      LockOnResume=false
    '';
  };
}
