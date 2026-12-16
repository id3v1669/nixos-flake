{
  config,
  lib,
  pkgs,
  ...
}: let
  domain = "git.owlm.org";
  httpPort = 3000;
  forgejoPkg = config.services.forgejo.package;

  # Convenience wrapper so `sudo forgejo-admin ...` works without manually
  # setting user/work-dir env vars on the Forgejo host (toptonf12).
  forgejoAdmin = pkgs.writeShellScriptBin "forgejo-admin" ''
    exec ${pkgs.util-linux}/bin/runuser -u ${config.services.forgejo.user} -- \
      env FORGEJO_WORK_DIR=${config.services.forgejo.stateDir} \
          FORGEJO_CUSTOM=${config.services.forgejo.customDir} \
          ${lib.getExe forgejoPkg} "$@"
  '';
in {
  services.forgejo = {
    enable = true;
    package = pkgs.forgejo-lts;
    database.type = "sqlite3";
    lfs.enable = true;

    dump = {
      enable = true;
      type = "tar.zst";
      interval = "04:31";
      age = "4w";
    };

    settings = {
      DEFAULT = {
        APP_NAME = "owlm git";
      };

      server = {
        DOMAIN = domain;
        ROOT_URL = "https://${domain}/";
        HTTP_ADDR = "0.0.0.0";
        HTTP_PORT = httpPort;
        DISABLE_SSH = true;
        OFFLINE_MODE = true;
      };

      session = {
        COOKIE_SECURE = true;
      };

      security = {
        REVERSE_PROXY_TRUSTED_PROXIES = "127.0.0.0/8,::1,10.100.0.1/32";
      };

      service = {
        DISABLE_REGISTRATION = true;
        REQUIRE_SIGNIN_VIEW = true;
        DEFAULT_KEEP_EMAIL_PRIVATE = true;
        NO_REPLY_ADDRESS = "noreply.owlm.org";
      };

      repository = {
        DEFAULT_PRIVATE = "private";
        FORCE_PRIVATE = true;
        DEFAULT_BRANCH = "main";
      };

      actions = {
        ENABLED = true;
        DEFAULT_ACTIONS_URL = "https://github.com";
        ARTIFACT_RETENTION_DAYS = 30;
        LOG_RETENTION_DAYS = 30;
      };

      picture = {
        DISABLE_GRAVATAR = true;
      };

      federation = {
        ENABLED = false;
      };
    };
  };

  # Only expose Forgejo HTTP over the WireGuard relay interface (and localhost).
  networking.firewall.interfaces.wg0.allowedTCPPorts = [httpPort];

  environment.systemPackages = [
    forgejoAdmin
  ];
}
