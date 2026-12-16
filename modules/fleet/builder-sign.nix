# Sign everything this box builds, so toptonf12 accepts it from the untrusted
# ci-push account. Inactive until keys.builderSignKeys has an entry for this host.
{
  config,
  lib,
  hostname,
  ...
}: let
  keys = import ./keys.nix;
in {
  programs.ssh.knownHosts.toptonf12.publicKey = keys.hostKeys.toptonf12;
  sops.secrets = lib.mkIf (keys.builderSignKeys ? ${hostname}) {
    fleet-builder-sign-key = {
      sopsFile = ./../../secrets + "/${hostname}/fleet.enc.yaml";
      key = "sign_key";
    };
  };
  nix.settings.secret-key-files =
    lib.mkIf (keys.builderSignKeys ? ${hostname}) [config.sops.secrets.fleet-builder-sign-key.path];
}
